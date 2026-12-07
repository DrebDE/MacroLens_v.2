import 'dart:convert';
import 'dart:math' as math;

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../models/portion_unit.dart';
import '../models/scan_estimate.dart';

const foodOnlyMessage =
    'No food or drink was detected in this photo. Take a clear photo of your meal or add it manually.';
const unclearPhotoMessage =
    'This photo is too blurry or dark to identify clearly. Retake in good lighting or add the food manually.';
const packagedFoodMessage =
    'Packaged food detected. For exact macros, enter the nutrition directly from the package label.';
const invalidScanMessage =
    'Could not read the scan result cleanly. Try another photo or add the food manually.';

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
      'Could not read a valid portion from this scan. Try another photo or add the food manually.',
    );
  }

  final cappedConfidence = math.min(.98, confidence);
  final guess =
      math.min(maxPortionGrams, math.max(1, rawGuess.round())).toDouble();

  // Keep a tight, calibrated precision band (+/-5% floor; tighten sloppy
  // spreads to +/-10% when identification confidence is high).
  double low = math.min(rawLow, math.max(1.0, guess * .95));
  double high = math.max(rawHigh, math.min(maxPortionGrams, guess * 1.05));
  if (cappedConfidence >= .80) {
    low = math.max(low, math.max(1.0, guess * .90));
    high = math.min(high, math.min(maxPortionGrams, guess * 1.10));
  }
  low = math.min(
    maxPortionGrams,
    math.max(1.0, ((low * 1e6).round() / 1e6).floorToDouble()),
  );
  high = math.min(
    maxPortionGrams,
    math.max(1.0, ((high * 1e6).round() / 1e6).ceilToDouble()),
  );
  if (low >= guess) low = math.max(1.0, guess - 1.0);
  if (high <= guess) high = math.min(maxPortionGrams, guess + 1.0);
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
      'Could not verify nutrition values for this scan. Try another photo or add the food manually.',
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
    confidence: cappedConfidence,
    portionGuessG: guess,
    portionLowG: low,
    portionHighG: high,
    aiFood: aiFood,
    isPackaged: isPackaged,
  );
}

/// Prefers a suitable verified catalog match; falls back to the scan nutrition
/// values when the dish is not in the database.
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
      'Could not identify the food name. Try another photo or add the food manually.',
    );
  }
  final cleaned = value
      .replaceAll(RegExp('[\\x00-\\x1F\\x7F]'), ' ')
      .replaceAll(RegExp('\\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) {
    throw const ScannerException(
      'Could not identify the food name. Try another photo or add the food manually.',
    );
  }
  return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
}
