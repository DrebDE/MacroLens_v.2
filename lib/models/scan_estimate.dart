import 'dart:typed_data';

import 'food.dart';

/// Classifies why a scan photo could not produce an estimate.
enum ScannerErrorKind {
  nonFood,
  unclear,
  packaged,
  network,
  unsupported,
  unavailable,
  invalid,
}

/// Validated primary food and portion range returned by Nouri's scanner.
class ScanEstimate {
  const ScanEstimate({
    required this.foodName,
    required this.confidence,
    required this.portionGuessG,
    required this.portionLowG,
    required this.portionHighG,
    required this.aiFood,
    this.isPackaged = false,
  });

  final String foodName;

  /// Internal food-identification confidence (capped below 1.0); kept out of
  /// everyday user-facing UI.
  final double confidence;
  final double portionGuessG;
  final double portionLowG;
  final double portionHighG;
  final Food aiFood;
  final bool isPackaged;

  int get confidencePercent => (confidence * 100).round();
}

/// User-facing scanner failure carrying retryability and error category.
class ScannerException implements Exception {
  const ScannerException(
    this.message, {
    this.retryable = true,
    this.kind = ScannerErrorKind.invalid,
  });

  final String message;
  final bool retryable;
  final ScannerErrorKind kind;

  @override
  String toString() => message;
}

/// Image bytes validated and resized for HTTPS upload.
class PreparedImage {
  const PreparedImage({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}
