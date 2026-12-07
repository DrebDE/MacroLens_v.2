import copy
import unittest

from validation import (
    AnalysisError,
    MAX_IMAGE_BYTES,
    validate_analysis,
    validate_image,
)


def valid_payload() -> dict:
    return {
        "food_detected": True,
        "items": [
            {
                "food_name": "Grilled chicken breast",
                "confidence": 0.82,
                "portion_guess_g": 180,
                "portion_low_g": 140,
                "portion_high_g": 230,
                "is_packaged": False,
                "nutrition_per_100g": {
                    "calories_kcal": 165,
                    "protein_g": 31,
                    "carbs_g": 0,
                    "fat_g": 3.6,
                },
            }
        ],
        "clarification": "",
    }


class AnalysisValidationTests(unittest.TestCase):
    def test_valid_response_is_cleaned(self) -> None:
        result = validate_analysis(valid_payload())
        self.assertTrue(result["food_detected"])
        self.assertEqual(len(result["items"]), 1)
        item = result["items"][0]
        self.assertEqual(item["food_name"], "Grilled chicken breast")
        self.assertEqual(item["confidence"], 0.82)
        self.assertEqual(item["portion_guess_g"], 180)
        # High-confidence (>=0.80) portion bounds are tightly calibrated within +/-10%.
        self.assertEqual(item["portion_low_g"], 162)
        self.assertEqual(item["portion_high_g"], 198)
        self.assertFalse(item["is_packaged"])
        self.assertEqual(
            item["nutrition_per_100g"],
            {
                "calories_kcal": 165.0,
                "protein_g": 31.0,
                "carbs_g": 0.0,
                "fat_g": 3.6,
            },
        )

    def test_non_food_is_rejected_with_reason(self) -> None:
        payload = {
            "food_detected": False,
            "rejection_reason": "non_food",
            "items": [],
            "clarification": "This photo shows only a keyboard.",
        }
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 422)
        self.assertEqual(context.exception.reason, "non_food")

    def test_unclear_photo_asks_for_clearer_view(self) -> None:
        payload = {
            "food_detected": False,
            "rejection_reason": "unclear",
            "items": [],
            "clarification": "Too blurry to identify.",
        }
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 422)
        self.assertEqual(context.exception.reason, "unclear")
        self.assertIn("clearer", context.exception.detail.lower())

    def test_packaged_unclear_prompts_label_entry(self) -> None:
        payload = {
            "food_detected": False,
            "rejection_reason": "packaged_unclear",
            "items": [],
            "clarification": "Sealed package cannot be identified.",
        }
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 422)
        self.assertEqual(context.exception.reason, "packaged_unclear")
        self.assertIn("label", context.exception.detail.lower())

    def test_true_without_items_is_rejected(self) -> None:
        payload = valid_payload()
        payload["items"] = []
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 422)

    def test_confidence_is_capped_below_one(self) -> None:
        payload = valid_payload()
        payload["items"][0]["confidence"] = 1.0
        result = validate_analysis(payload)
        self.assertEqual(result["items"][0]["confidence"], 0.98)

    def test_confidence_above_one_is_invalid(self) -> None:
        payload = valid_payload()
        payload["items"][0]["confidence"] = 1.2
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 502)

    def test_tight_portion_bounds_keep_calibrated_margin(self) -> None:
        payload = valid_payload()
        item = payload["items"][0]
        item["portion_guess_g"] = 100
        item["portion_low_g"] = 100
        item["portion_high_g"] = 100
        result = validate_analysis(payload)
        item = result["items"][0]
        self.assertLess(item["portion_low_g"], item["portion_guess_g"])
        self.assertGreater(item["portion_high_g"], item["portion_guess_g"])
        self.assertEqual(item["portion_low_g"], 95)
        self.assertEqual(item["portion_high_g"], 105)

    def test_known_food_is_grounded_to_verified_database(self) -> None:
        payload = valid_payload()
        # Simulate noisy model nutrition for grilled chicken breast.
        payload["items"][0]["nutrition_per_100g"] = {
            "calories_kcal": 225,
            "protein_g": 24,
            "carbs_g": 4,
            "fat_g": 12.5,
        }
        result = validate_analysis(payload)
        self.assertEqual(
            result["items"][0]["nutrition_per_100g"],
            {
                "calories_kcal": 165.0,
                "protein_g": 31.0,
                "carbs_g": 0.0,
                "fat_g": 3.6,
            },
        )

    def test_preparation_mismatch_does_not_falsely_substitute(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "Deep fried chicken breast"
        payload["items"][0]["nutrition_per_100g"] = {
            "calories_kcal": 268,
            "protein_g": 24.0,
            "carbs_g": 9.0,
            "fat_g": 15.0,
        }
        result = validate_analysis(payload)
        # Must NOT overwrite deep-fried chicken with grilled chicken (165 kcal).
        self.assertEqual(result["items"][0]["nutrition_per_100g"]["calories_kcal"], 268.0)

    def test_atwater_drift_is_reconciled_on_novel_dishes(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "Matcha custard tart"
        # 4*6 + 4*30 + 9*14 = 24 + 120 + 126 = 270 kcal; model drifted to 305.
        payload["items"][0]["nutrition_per_100g"] = {
            "calories_kcal": 305,
            "protein_g": 6.0,
            "carbs_g": 30.0,
            "fat_g": 14.0,
        }
        result = validate_analysis(payload)
        self.assertEqual(result["items"][0]["nutrition_per_100g"]["calories_kcal"], 270.0)

    def test_grossly_contradictory_calories_are_rejected(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "Mystery pastry"
        # 30g fat alone is 270 kcal, yet calories_kcal claims 40 kcal.
        payload["items"][0]["nutrition_per_100g"] = {
            "calories_kcal": 40,
            "protein_g": 5.0,
            "carbs_g": 10.0,
            "fat_g": 30.0,
        }
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 502)

    def test_alcoholic_drink_bypasses_strict_atwater_rejection(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "Craft amber lager"
        payload["items"][0]["nutrition_per_100g"] = {
            "calories_kcal": 48,
            "protein_g": 0.5,
            "carbs_g": 4.0,
            "fat_g": 0.0,
        }
        result = validate_analysis(payload)
        self.assertEqual(result["items"][0]["nutrition_per_100g"]["calories_kcal"], 48.0)

    def test_low_above_guess_is_invalid(self) -> None:
        payload = valid_payload()
        payload["items"][0]["portion_low_g"] = 200
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 502)

    def test_portion_above_limit_is_invalid(self) -> None:
        payload = valid_payload()
        payload["items"][0]["portion_high_g"] = 5001
        with self.assertRaises(AnalysisError):
            validate_analysis(payload)

    def test_impossible_nutrition_is_rejected(self) -> None:
        payload = valid_payload()
        payload["items"][0]["nutrition_per_100g"]["protein_g"] = 120
        with self.assertRaises(AnalysisError) as context:
            validate_analysis(payload)
        self.assertEqual(context.exception.status_code, 502)

    def test_macros_that_exceed_mass_are_rejected(self) -> None:
        payload = valid_payload()
        payload["items"][0]["nutrition_per_100g"].update(
            {"protein_g": 40, "carbs_g": 40, "fat_g": 40}
        )
        with self.assertRaises(AnalysisError):
            validate_analysis(payload)

    def test_boolean_is_not_a_number(self) -> None:
        payload = valid_payload()
        payload["items"][0]["confidence"] = True
        with self.assertRaises(AnalysisError):
            validate_analysis(payload)

    def test_food_name_control_characters_are_cleaned(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "  Grilled\nchicken\u0000 breast  "
        result = validate_analysis(payload)
        self.assertEqual(result["items"][0]["food_name"], "Grilled chicken breast")

    def test_food_name_is_bounded(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "Chicken " * 40
        result = validate_analysis(payload)
        self.assertEqual(len(result["items"][0]["food_name"]), 120)

    def test_punctuation_only_name_is_rejected(self) -> None:
        payload = valid_payload()
        payload["items"][0]["food_name"] = "!!! ***"
        with self.assertRaises(AnalysisError):
            validate_analysis(payload)

    def test_only_first_item_is_returned(self) -> None:
        payload = valid_payload()
        second = copy.deepcopy(payload["items"][0])
        second["food_name"] = "Side salad"
        payload["items"].append(second)
        result = validate_analysis(payload)
        self.assertEqual(len(result["items"]), 1)
        self.assertEqual(result["items"][0]["food_name"], "Grilled chicken breast")

    def test_clarification_is_bounded(self) -> None:
        payload = valid_payload()
        payload["clarification"] = "x" * 500
        result = validate_analysis(payload)
        self.assertEqual(len(result["clarification"]), 200)


class ImageValidationTests(unittest.TestCase):
    def test_jpeg_signature(self) -> None:
        self.assertEqual(validate_image(b"\xff\xd8\xff\xe0" + b"0" * 20), "image/jpeg")

    def test_png_signature(self) -> None:
        self.assertEqual(validate_image(b"\x89PNG\r\n\x1a\n" + b"0" * 20), "image/png")

    def test_webp_signature(self) -> None:
        data = b"RIFF" + b"\x00\x00\x00\x00" + b"WEBP" + b"0" * 20
        self.assertEqual(validate_image(data), "image/webp")

    def test_gif_signature(self) -> None:
        self.assertEqual(validate_image(b"GIF89a" + b"0" * 20), "image/gif")
        self.assertEqual(validate_image(b"GIF87a" + b"0" * 20), "image/gif")

    def test_heic_is_rejected(self) -> None:
        data = b"\x00\x00\x00\x18ftypheic" + b"0" * 20
        with self.assertRaises(AnalysisError) as context:
            validate_image(data)
        self.assertEqual(context.exception.status_code, 415)

    def test_unknown_bytes_are_rejected(self) -> None:
        with self.assertRaises(AnalysisError) as context:
            validate_image(b"not an image")
        self.assertEqual(context.exception.status_code, 415)

    def test_empty_image_is_rejected(self) -> None:
        with self.assertRaises(AnalysisError) as context:
            validate_image(b"")
        self.assertEqual(context.exception.status_code, 400)

    def test_size_limit_constant_is_15_mb(self) -> None:
        self.assertEqual(MAX_IMAGE_BYTES, 15 * 1024 * 1024)


if __name__ == "__main__":
    unittest.main()
