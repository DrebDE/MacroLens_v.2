"""Server-side verified food composition reference lookup.

Loads the bundled USDA/FNRI-derived food database (`food_database.json`) using
only the Python standard library and provides high-precision matching so known
foods return consistent, laboratory-grounded per-100g nutrition instead of
noisy model guesses.
"""

from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path
import re

_FILLER_WORDS = frozenset(
    {
        "a",
        "an",
        "the",
        "of",
        "with",
        "and",
        "in",
        "on",
        "plate",
        "bowl",
        "serving",
        "some",
        "piece",
        "slice",
        "cup",
        "glass",
        "fresh",
        "homemade",
        "cooked",
        "plain",
        "style",
    }
)

# Preparation words that materially change fat/calorie density. If one side
# carries one of these modifiers and the other does not, refuse to substitute.
_PREP_MODIFIERS = frozenset(
    {
        "fried",
        "deep",
        "breaded",
        "battered",
        "crispy",
        "creamy",
        "butter",
        "buttered",
        "cheese",
        "cheesy",
        "glazed",
        "sweetened",
        "sugar",
        "syrup",
        "raw",
        "dry",
        "dried",
        "boiled",
        "steamed",
        "grilled",
        "baked",
        "roasted",
        "skinless",
    }
)


@dataclass(frozen=True)
class ReferenceFood:
    id: str
    name: str
    calories_kcal: float
    protein_g: float
    carbs_g: float
    fat_g: float
    serving_g: float | None
    aliases: tuple[str, ...]


def normalize_food_text(value: str) -> str:
    cleaned = re.sub(r"[^a-z0-9\s]", " ", value.lower())
    return re.sub(r"\s+", " ", cleaned).strip()


def _stem(token: str) -> str:
    if token.endswith("ies") and len(token) > 4:
        return token[:-3] + "y"
    if token.endswith("oes") and len(token) > 4:
        return token[:-2]
    if (
        len(token) > 3
        and token.endswith("s")
        and not token.endswith("ss")
        and not token.endswith("us")
    ):
        return token[:-1]
    return token


def _match_tokens(normalized: str) -> set[str]:
    return {
        _stem(tok)
        for tok in normalized.split(" ")
        if tok and _stem(tok) not in _FILLER_WORDS
    }


def _prep_set(normalized: str) -> set[str]:
    return {tok for tok in normalized.split(" ") if tok in _PREP_MODIFIERS}


def _load_reference_foods() -> tuple[ReferenceFood, ...]:
    candidates = [
        Path(__file__).resolve().parent / "food_database.json",
        Path(__file__).resolve().parent.parent / "assets" / "food_database.json",
    ]
    for path in candidates:
        if not path.is_file():
            continue
        try:
            raw = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        rows = raw.get("foods") if isinstance(raw, dict) else None
        if not isinstance(rows, list):
            continue
        loaded: list[ReferenceFood] = []
        for row in rows:
            if not isinstance(row, list) or len(row) < 10:
                continue
            try:
                food_id = str(row[0]).strip()
                name = str(row[1]).strip()
                kcal = float(row[3])
                protein = float(row[4])
                carbs = float(row[5])
                fat = float(row[6])
                serving = float(row[7]) if row[7] is not None else None
                raw_aliases = str(row[9]) if isinstance(row[9], str) else ""
                aliases = tuple(
                    a.strip() for a in raw_aliases.split("|") if a.strip()
                )
            except (TypeError, ValueError):
                continue
            if food_id and name:
                loaded.append(
                    ReferenceFood(
                        id=food_id,
                        name=name,
                        calories_kcal=round(kcal, 1),
                        protein_g=round(protein, 1),
                        carbs_g=round(carbs, 1),
                        fat_g=round(fat, 1),
                        serving_g=serving if serving and serving > 0 else None,
                        aliases=aliases,
                    )
                )
        if loaded:
            return tuple(loaded)
    return ()


REFERENCE_FOODS: tuple[ReferenceFood, ...] = _load_reference_foods()


def match_reference_food(food_name: str) -> ReferenceFood | None:
    """High-precision lookup against the verified food database.

    Returns a ReferenceFood only when the name or alias matches cleanly without
    conflicting cooking/preparation modifiers (e.g., never substitutes grilled
    chicken for fried chicken).
    """
    normalized_query = normalize_food_text(food_name)
    if not normalized_query:
        return None
    query_tokens = _match_tokens(normalized_query)
    if not query_tokens:
        return None
    query_preps = _prep_set(normalized_query)

    best: ReferenceFood | None = None
    best_score = 0.0

    for food in REFERENCE_FOODS:
        candidate_names = (food.name, *food.aliases)
        food_norm_name = normalize_food_text(food.name)
        food_preps = _prep_set(food_norm_name)
        for raw_name in candidate_names:
            normalized_candidate = normalize_food_text(raw_name)
            if not normalized_candidate:
                continue

            score = 0.0
            if normalized_candidate == normalized_query:
                score = 1000.0
            else:
                # Avoid cross-preparation substitution (e.g., fried vs grilled,
                # dry vs cooked, breaded vs plain).
                cand_preps = _prep_set(normalized_candidate) | food_preps
                if query_preps and cand_preps and not (query_preps & cand_preps):
                    continue
                if query_preps - cand_preps and (
                    query_preps & {"fried", "deep", "breaded", "battered", "creamy", "dry", "raw"}
                ):
                    continue

                candidate_tokens = _match_tokens(normalized_candidate)
                if not candidate_tokens:
                    continue
                if query_tokens == candidate_tokens:
                    score = 950.0
                else:
                    common = len(query_tokens & candidate_tokens)
                    if common == 0:
                        continue
                    precision = common / len(query_tokens)
                    recall = common / len(candidate_tokens)
                    f1 = 2 * precision * recall / (precision + recall)
                    if precision >= 0.70 and recall >= 0.70 and f1 >= 0.78:
                        score = 500.0 + f1 * 400.0 + common * 10.0

            if score > best_score:
                best_score = score
                best = food

    return best
