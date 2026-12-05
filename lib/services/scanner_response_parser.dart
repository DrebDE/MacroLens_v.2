import 'dart:convert';
import 'dart:math' as math;

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../models/portion_unit.dart';
import '../models/scan_estimate.dart';

const foodOnlyMessage =
    'Nouri scans food and drinks only. Try a clear photo of your meal or add the food manually.';
const unclearPhotoMessage =
    'That photo isn’t clear enough to identify the food. Try a clearer, well-lit photo or add the food manually.';
const packagedFoodMessage =
    'This looks like packaged food, and Nouri can’t verify the exact product or serving from the photo. Enter the nutrition from the package label instead.';
const invalidScanMessage =
    'Nouri returned an estimate the app could not use. Try another photo or add the food manually.';

/// Cleans and truncates untrusted error detail strings from the backend.
String? safeScannerDetail(String value) {
  final cleaned = value
      .replaceAll(RegExp('[\\x00-\\x1F\\x7F]'), ' ')
      .replaceAll(RegExp('\\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return null;
  return cleaned.length > 220 ? cleaned.substring(0, 220) : cleaned;
}

/// Maps a rejection reason/detail into a typed [ScannerException].
ScannerException classifyScanRejection(String? detail, String? reason) {
  final lower = (detail ?? '').toLowerCase();
  if (reason == 'packaged_unclear' ||
      lower.contains('package') ||
      lower.contains('label')) {
    return ScannerException(
      detail ?? packagedFoodMessage,
      retryable: false,
      kind: ScannerErrorKind.packaged,
    );
  }
  if (reason == 'unclear' ||
      lower.contains('blurry') ||
      lower.contains('clearer') ||
      lower.contains('unclear') ||
      lower.contains('too dark')) {
    return ScannerException(
      detail ?? unclearPhotoMessage,
      retryable: false,
      kind: ScannerErrorKind.unclear,
    );
  }
  return ScannerException(
    detail ?? foodOnlyMessage,
    retryable: false,
    kind: ScannerErrorKind.nonFood,
  );
}

/// Parses and validates the structured scanner response before the UI can use
/// it. Non-food, unclear, malformed, or implausible results are rejected.
ScanEstimate parseScanResponse(String body) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    throw const ScannerException(invalidScanMessage);
  }
  if (decoded is! Map) {
    throw const ScannerException(invalidScanMessage);
  }
  if (decoded['food_detected'] != true) {
    final reason = decoded['rejection_reason'] is String
        ? (decoded['rejection_reason'] as String).trim().toLowerCase()
        : null;
    final clarification = decoded['clarification'] is String
        ? safeScannerDetail(decoded['clarification'] as String)
        : null;
    throw classifyScanRejection(clarification, reason);
  }
  final items = decoded['items'];
  if (items is! List || items.isEmpty) {
    throw const ScannerException(
      foodOnlyMessage,
      retryable: false,
      kind: ScannerErrorKind.nonFood,
    );
  }
  final item = items.first;
  if (item is! Map) {
    throw const ScannerException(invalidScanMessage);
  }

  final foodName = _cleanName(item['food_name']);
  final confidence = _number(item['confidence']);
  final rawGuess = _number(item['portion_guess_g']);
  final rawLow = _number(item['portion_low_g']);
  final rawHigh = _number(item['portion_high_g']);
  if (confidence == null ||
      confidence < 0 ||
      confidence > 1 ||
      rawGuess == null ||
      rawLow == null ||
      rawHigh == null ||
      rawLow < 1 ||
      rawGuess < 1 ||
      rawHigh > maxPortionGrams ||
      rawLow > rawGuess ||
      rawGuess > rawHigh) {
    throw const ScannerException(
      'Nouri returned a portion estimate the app could not use. Try another photo or add the food manually.',
    );
  }

  final guess =
      math.min(maxPortionGrams, math.max(1, rawGuess.round())).toDouble();
  // A photo is not a scale. Keep a visible low/high range even if a provider
  // returns an unrealistically tight bound.
  var low = math.min(rawLow, math.max(1, guess * .8)).floorToDouble();
  var high =
      math.max(rawHigh, math.min(maxPortionGrams, guess * 1.2)).ceilToDouble();
  low = math.min(maxPortionGrams, math.max(1, low)).toDouble();
  high = math.min(maxPortionGrams, math.max(1, high)).toDouble();
  if (low >= guess) low = math.max(1, guess - 1);
  if (high <= guess) high = math.min(maxPortionGrams, guess + 1);
  if (!(low <= guess && guess <= high)) {
    throw const ScannerException(invalidScanMessage);
  }

  final nutrition = item['nutrition_per_100g'];
  if (nutrition is! Map) {
    throw const ScannerException(invalidScanMessage);
  }
  final kcal = _number(nutrition['calories_kcal']);
  final protein = _number(nutrition['protein_g']);
  final carbs = _number(nutrition['carbs_g']);
  final fat = _number(nutrition['fat_g']);
  if (kcal == null ||
      protein == null ||
      carbs == null ||
      fat == null ||
      !Food.plausiblePer100(
        kcal: kcal,
        protein: protein,
        carbs: carbs,
        fat: fat,
      )) {
    throw const ScannerException(
      'Nouri returned nutrition values that do not look right. Try another photo or add the food manually.',
    );
  }

  final isPackaged = item['is_packaged'] == true;
  final aiFood = Food(
    foodName,
    kcal,
    protein,
    carbs,
    fat,
    <String>[foodName],
    source: FoodSource.aiEstimate,
  );
  return ScanEstimate(
    foodName: foodName,
    confidence: math.min(.95, confidence),
    portionGuessG: guess,
    portionLowG: low,
    portionHighG: high,
    aiFood: aiFood,
    isPackaged: isPackaged,
  );
}

/// Prefers a suitable catalog match; falls back to Nouri's clearly labeled
/// estimate when there is no suitable match.
Food preferredScanFood(
  ScanEstimate estimate, {
  FoodCatalog? catalog,
  List<Food> customFoods = const [],
}) =>
    (catalog ?? FoodCatalog.active)
        .matchFood(estimate.foodName, customFoods: customFoods) ??
    estimate.aiFood;

double? _number(Object? value) {
  if (value is! num) return null;
  final result = value.toDouble();
  return result.isFinite ? result : null;
}

String _cleanName(Object? value) {
  if (value is! String) {
    throw const ScannerException(
      'Nouri did not return a usable food name. Try another photo or add the food manually.',
    );
  }
  final cleaned = value
      .replaceAll(RegExp('[\\x00-\\x1F\\x7F]'), ' ')
      .replaceAll(RegExp('\\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) {
    throw const ScannerException(
      'Nouri did not return a usable food name. Try another photo or add the food manually.',
    );
  }
  return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
}
