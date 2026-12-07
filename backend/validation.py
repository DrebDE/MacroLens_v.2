"""Pure validation and precision-grounding helpers for the MacroLens scanner.

Uses only the Python standard library so validation rules can be unit-tested
without installing FastAPI, Pillow, or HTTP clients. Every vision-provider
response passes through `validate_analysis` before reaching the mobile app.
"""

from __future__ import annotations

import math
import re
from typing import Any

from food_reference import match_reference_food

FOOD_ONLY_MESSAGE = (
    "No food or drink was detected in this photo. Take a clear photo of your meal or add it manually."
)
UNCLEAR_PHOTO_MESSAGE = (
    "This photo is too blurry or dark. Take a clearer photo in good lighting or add the food manually."
)
PACKAGED_FOOD_MESSAGE = (
    "Packaged food detected. For exact macros, enter the nutrition directly from the package label."
)
INVALID_ESTIMATE_MESSAGE = (
    "Could not read a valid food portion from this scan. Try another photo or add the food manually."
)
INVALID_NUTRITION_MESSAGE = (
    "Could not verify nutrition values for this scan. Try another photo or add the food manually."
)
UNREADABLE_IMAGE_MESSAGE = "Upload a readable JPEG, PNG, GIF, or WebP photo."

MIN_PORTION_G = 1.0
MAX_PORTION_G = 5000.0
MAX_IMAGE_BYTES = 15 * 1024 * 1024

VALID_REJECTION_REASONS = {"non_food", "unclear", "packaged_unclear"}

_ALCOHOL_KEYWORDS = frozenset(
    {
        "beer",
        "wine",
        "cocktail",
        "vodka",
        "whiskey",
        "whisky",
        "rum",
        "gin",
        "tequila",
        "soju",
        "sake",
        "brandy",
        "champagne",
        "cider",
        "liquor",
        "ale",
        "lager",
        "stout",
        "prosecco",
        "margarita",
        "mojito",
        "sangria",
        "alcohol",
    }
)


class AnalysisError(Exception):
    """A validation failure that maps directly to an HTTP error."""

    def __init__(
        self,
        status_code: int,
        detail: str,
        *,
        reason: str | None = None,
    ) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail
        self.reason = reason


def _finite_number(value: Any) -> bool:
    # bool is a subclass of int; JSON true/false is not a nutrition number.
    return (
        isinstance(value, (int, float))
        and not isinstance(value, bool)
        and math.isfinite(float(value))
    )


def _number(value: Any) -> float | None:
    if not _finite_number(value):
        return None
    return float(value)


def _clean_text(value: Any, max_length: int) -> str:
    if not isinstance(value, str):
        return ""
    cleaned = re.sub(r"\s+", " ", value).strip()
    cleaned = "".join(ch for ch in cleaned if ch.isprintable())
    return cleaned[:max_length]


def _is_alcoholic_drink(food_name: str) -> bool:
    tokens = set(re.findall(r"[a-z]+", food_name.lower()))
    return bool(tokens & _ALCOHOL_KEYWORDS)


def _reconcile_nutrition(
    food_name: str,
    calories: float,
    protein: float,
    carbs: float,
    fat: float,
) -> tuple[float, float, float, float]:
    """Anchors known foods to verified USDA/FNRI composition and verifies
    Atwater energy conservation (`4*P + 4*C + 9*F`) on novel dishes.
    """
    ref = match_reference_food(food_name)
    if ref is not None:
        return (ref.calories_kcal, ref.protein_g, ref.carbs_g, ref.fat_g)

    if _is_alcoholic_drink(food_name):
        return (round(calories, 1), round(protein, 1), round(carbs, 1), round(fat, 1))

    atwater_max = 4.0 * protein + 4.0 * carbs + 9.0 * fat
    # High-fiber foods yield ~1.5-2 kcal per gram of fiber carbohydrate.
    atwater_min = 4.0 * protein + 1.5 * carbs + 9.0 * fat

    # Reject grossly contradictory calorie-vs-macro hallucinations.
    upper_reject = atwater_max + max(90.0, 0.45 * atwater_max)
    lower_reject = atwater_min - max(65.0, 0.40 * atwater_min)
    if calories > upper_reject or calories < lower_reject:
        raise AnalysisError(502, INVALID_NUTRITION_MESSAGE)

    # Reconcile minor calorie drift so calories and macros stay mathematically consistent.
    if calories > atwater_max + 15.0:
        calories = atwater_max
    elif calories < atwater_min - 15.0:
        calories = atwater_min

    return (
        round(max(0.0, min(900.0, calories)), 1),
        round(protein, 1),
        round(carbs, 1),
        round(fat, 1),
    )


def sniff_image_type(data: bytes) -> str | None:
    """Identifies supported image signatures without trusting upload metadata."""
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith(b"GIF87a") or data.startswith(b"GIF89a"):
        return "image/gif"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return None


def validate_image(data: bytes) -> str:
    """Validates image size and signature, returning the detected MIME type.

    Supports JPEG, PNG, GIF, and WebP. HEIC/HEIF and non-image bytes are
    rejected with HTTP 415.
    """
    if not data:
        raise AnalysisError(
            400, "The uploaded photo is empty. Choose a photo and try again."
        )
    if len(data) > MAX_IMAGE_BYTES:
        raise AnalysisError(413, "Image must be 15 MB or smaller.")
    detected = sniff_image_type(data)
    if detected is None:
        raise AnalysisError(415, UNREADABLE_IMAGE_MESSAGE)
    return detected


def _rejection_error(payload: dict[str, Any]) -> AnalysisError:
    raw_reason = _clean_text(payload.get("rejection_reason"), 32).lower()
    clarification = _clean_text(payload.get("clarification"), 200)
    lower_clar = clarification.lower()

    if raw_reason == "packaged_unclear" or (
        not raw_reason and ("package" in lower_clar or "label" in lower_clar)
    ):
        return AnalysisError(422, PACKAGED_FOOD_MESSAGE, reason="packaged_unclear")

    if raw_reason == "unclear" or (
        not raw_reason
        and any(
            word in lower_clar
            for word in ("blurry", "unclear", "too dark", "clearer", "obscured")
        )
    ):
        return AnalysisError(422, UNCLEAR_PHOTO_MESSAGE, reason="unclear")

    return AnalysisError(422, FOOD_ONLY_MESSAGE, reason="non_food")


def validate_analysis(payload: Any) -> dict[str, Any]:
    """Returns a clean, precision-validated response or raises AnalysisError.

    Only one primary food or combined dish is returned. Known foods are
    grounded against verified USDA/FNRI composition values, novel dishes are
    verified for Atwater energy conservation, and portion bounds stay tightly
    calibrated around the central estimate.
    """
    if not isinstance(payload, dict):
        raise AnalysisError(502, INVALID_ESTIMATE_MESSAGE)

    if payload.get("food_detected") is not True:
        raise _rejection_error(payload)

    items = payload.get("items")
    if not isinstance(items, list) or not items:
        raise _rejection_error(payload)

    item = items[0]
    if not isinstance(item, dict):
        raise AnalysisError(502, INVALID_ESTIMATE_MESSAGE)

    food_name = _clean_text(item.get("food_name"), 120)
    if not food_name or not any(ch.isalnum() for ch in food_name):
        raise AnalysisError(502, INVALID_ESTIMATE_MESSAGE)

    confidence = _number(item.get("confidence"))
    raw_guess = _number(item.get("portion_guess_g"))
    raw_low = _number(item.get("portion_low_g"))
    raw_high = _number(item.get("portion_high_g"))
    if (
        confidence is None
        or raw_guess is None
        or raw_low is None
        or raw_high is None
        or not 0 <= confidence <= 1
        or not MIN_PORTION_G <= raw_low <= raw_guess <= raw_high <= MAX_PORTION_G
    ):
        raise AnalysisError(502, INVALID_ESTIMATE_MESSAGE)

    capped_confidence = round(min(confidence, 0.98), 2)
    guess = int(max(MIN_PORTION_G, min(MAX_PORTION_G, round(raw_guess))))

    # Enforce a tight, calibrated portion band: at least +/-5% around guess,
    # and cap sloppy wide spreads when visual identification confidence is high.
    min_low = max(MIN_PORTION_G, guess * 0.95)
    min_high = min(MAX_PORTION_G, guess * 1.05)
    low = min(raw_low, min_low)
    high = max(raw_high, min_high)
    if capped_confidence >= 0.80:
        low = max(low, max(MIN_PORTION_G, guess * 0.90))
        high = min(high, min(MAX_PORTION_G, guess * 1.10))

    low_int = max(1, math.floor(round(low, 6)))
    high_int = min(int(MAX_PORTION_G), math.ceil(round(high, 6)))
    if low_int >= guess:
        low_int = max(1, guess - 1)
    if high_int <= guess:
        high_int = min(int(MAX_PORTION_G), guess + 1)
    if not low_int <= guess <= high_int:
        raise AnalysisError(502, INVALID_ESTIMATE_MESSAGE)

    nutrition = item.get("nutrition_per_100g")
    if not isinstance(nutrition, dict):
        raise AnalysisError(502, INVALID_NUTRITION_MESSAGE)
    calories = _number(nutrition.get("calories_kcal"))
    protein = _number(nutrition.get("protein_g"))
    carbs = _number(nutrition.get("carbs_g"))
    fat = _number(nutrition.get("fat_g"))
    if (
        calories is None
        or protein is None
        or carbs is None
        or fat is None
        or not 0 <= calories <= 900
        or any(not 0 <= macro <= 100 for macro in (protein, carbs, fat))
        or protein + carbs + fat > 105
    ):
        raise AnalysisError(502, INVALID_NUTRITION_MESSAGE)

    final_kcal, final_protein, final_carbs, final_fat = _reconcile_nutrition(
        food_name, calories, protein, carbs, fat
    )

    clarification = _clean_text(payload.get("clarification"), 200)
    is_packaged = item.get("is_packaged") is True
    return {
        "food_detected": True,
        "items": [
            {
                "food_name": food_name,
                "confidence": capped_confidence,
                "portion_guess_g": guess,
                "portion_low_g": low_int,
                "portion_high_g": high_int,
                "is_packaged": is_packaged,
                "nutrition_per_100g": {
                    "calories_kcal": final_kcal,
                    "protein_g": final_protein,
                    "carbs_g": final_carbs,
                    "fat_g": final_fat,
                },
            }
        ],
        "clarification": clarification,
    }
