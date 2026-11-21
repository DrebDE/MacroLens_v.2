import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image/image.dart' as img;

import 'catalog.dart';
import 'models.dart';

/// Compile-time scanner configuration. Private values live in a git-ignored
/// build config file (`--dart-define-from-file=private_config.json`) and are
/// never rendered in the app UI.
class AppConfig {
  static const scannerUrl =
      String.fromEnvironment('MACROS_API_URL', defaultValue: '');
  static const scannerAccessToken =
      String.fromEnvironment('SCANNER_ACCESS_TOKEN', defaultValue: '');

  static ScannerService createScannerService() => ScannerService(
        endpoint: scannerUrl,
        accessToken: scannerAccessToken,
      );
}

enum ScannerErrorKind {
  nonFood,
  unclear,
  packaged,
  network,
  unsupported,
  unavailable,
  invalid,
}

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

const int maxUploadImageBytes = 15 * 1024 * 1024;
const int targetMaxImageDimension = 1600;
const int resizeTriggerBytes = 1200 * 1024;

const foodOnlyMessage =
    'Nouri scans food and drinks only. Try a clear photo of your meal or add the food manually.';
const unclearPhotoMessage =
    'That photo isn’t clear enough to identify the food. Try a clearer, well-lit photo or add the food manually.';
const packagedFoodMessage =
    'This looks like packaged food, and Nouri can’t verify the exact product or serving from the photo. Enter the nutrition from the package label instead.';
const invalidScanMessage =
    'Nouri returned an estimate the app could not use. Try another photo or add the food manually.';

/// Inspects actual image file signatures (magic bytes) without trusting the
/// filename or platform MIME string.
String? sniffImageMime(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38 &&
      (bytes[4] == 0x37 || bytes[4] == 0x39) &&
      bytes[5] == 0x61) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}

/// Validates actual image bytes and resizes oversized photos off the UI thread
/// so uploads stay fast over mobile data.
Future<PreparedImage> prepareImageForUpload({
  required Uint8List bytes,
  required String filename,
  bool resizeOversized = true,
}) async {
  if (bytes.isEmpty) {
    throw const ScannerException(
      'That photo could not be read. Choose it again or take a new photo.',
      kind: ScannerErrorKind.unsupported,
    );
  }
  if (bytes.length > maxUploadImageBytes) {
    throw const ScannerException(
      'That photo is larger than 15 MB. Choose a smaller photo or add the food manually.',
      retryable: false,
      kind: ScannerErrorKind.unsupported,
    );
  }
  final detectedMime = sniffImageMime(bytes);
  if (detectedMime == null) {
    throw const ScannerException(
      'That image format is not supported. Choose a JPEG, PNG, GIF, or WebP photo.',
      retryable: false,
      kind: ScannerErrorKind.unsupported,
    );
  }

  // Keep small images or animated GIFs intact; resize oversized JPEG/PNG/WebP.
  if (!resizeOversized ||
      detectedMime == 'image/gif' ||
      bytes.length <= resizeTriggerBytes) {
    return PreparedImage(
      bytes: bytes,
      filename: safeImageFilename(filename, detectedMime),
      mimeType: detectedMime,
    );
  }

  final resized = await Isolate.run(() => _resizeIfNeeded(bytes));
  if (resized == null) {
    // If decoding failed on a non-standard header, fall back to original bytes
    // only if under limit; the server also validates the image content.
    return PreparedImage(
      bytes: bytes,
      filename: safeImageFilename(filename, detectedMime),
      mimeType: detectedMime,
    );
  }
  return PreparedImage(
    bytes: resized,
    filename: safeImageFilename(filename, 'image/jpeg', forceExtension: '.jpg'),
    mimeType: 'image/jpeg',
  );
}

Uint8List? _resizeIfNeeded(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    final maxSide = math.max(oriented.width, oriented.height);
    final img.Image target;
    if (maxSide > targetMaxImageDimension) {
      if (oriented.width >= oriented.height) {
        target = img.copyResize(
          oriented,
          width: targetMaxImageDimension,
          interpolation: img.Interpolation.linear,
        );
      } else {
        target = img.copyResize(
          oriented,
          height: targetMaxImageDimension,
          interpolation: img.Interpolation.linear,
        );
      }
    } else {
      target = oriented;
    }
    final encoded = Uint8List.fromList(img.encodeJpg(target, quality: 82));
    return encoded.length < bytes.length ? encoded : null;
  } catch (_) {
    return null;
  }
}

String safeImageFilename(
  String name,
  String mimeType, {
  String? forceExtension,
}) {
  var cleaned = name.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_').trim();
  if (cleaned.isNotEmpty) {
    if (cleaned.length > 80) {
      cleaned = cleaned.substring(cleaned.length - 80);
    }
    if (forceExtension != null) {
      final dot = cleaned.lastIndexOf('.');
      cleaned = dot > 0
          ? '${cleaned.substring(0, dot)}$forceExtension'
          : '$cleaned$forceExtension';
    }
    return cleaned;
  }
  return switch (mimeType) {
    'image/png' => 'food.png',
    'image/gif' => 'food.gif',
    'image/webp' => 'food.webp',
    _ => 'food.jpg',
  };
}

/// Hosted food-scanner client. Sends ONLY the selected photo (and optional
/// build access token). Profile measurements, credentials, and meal history
/// never leave the device through this service.
class ScannerService {
  ScannerService({
    required String endpoint,
    required String accessToken,
    http.Client? client,
  })  : _rawEndpoint = endpoint.trim(),
        _accessToken = accessToken.trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  final String _rawEndpoint;
  final String _accessToken;
  final http.Client _client;
  final bool _ownsClient;

  String? get configurationError {
    if (_rawEndpoint.isEmpty) {
      return 'AI scanning isn’t available right now. You can still add food manually.';
    }
    final uri = Uri.tryParse(_rawEndpoint);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'AI scanning isn’t available right now. You can still add food manually.';
    }
    if (uri.scheme == 'https') return null;
    if (uri.scheme == 'http' && _isLoopback(uri.host)) return null;
    if (uri.scheme == 'http' && kDebugMode && _isPrivateNetworkHost(uri.host)) {
      return null;
    }
    return 'AI scanning needs a secure connection. You can still add food manually.';
  }

  bool get isConfigured => configurationError == null;

  static bool _isLoopback(String host) =>
      host == 'localhost' ||
      host == '127.0.0.1' ||
      host == '::1' ||
      host == '10.0.2.2';

  static bool _isPrivateNetworkHost(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
      octets.add(value);
    }
    if (octets[0] == 10) return true;
    if (octets[0] == 192 && octets[1] == 168) return true;
    if (octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31) return true;
    return false;
  }

  Future<ScanEstimate> analyze({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final configError = configurationError;
    if (configError != null) {
      throw ScannerException(
        configError,
        retryable: false,
        kind: ScannerErrorKind.unavailable,
      );
    }
    if (bytes.isEmpty) {
      throw const ScannerException(
        'That photo could not be read. Choose it again or take a new photo.',
        kind: ScannerErrorKind.unsupported,
      );
    }
    if (bytes.length > maxUploadImageBytes) {
      throw const ScannerException(
        'That photo is larger than 15 MB. Choose a smaller photo or add the food manually.',
        retryable: false,
        kind: ScannerErrorKind.unsupported,
      );
    }
    if (!isSupportedImageMime(mimeType)) {
      throw const ScannerException(
        'That image format is not supported. Choose a JPEG, PNG, GIF, or WebP photo.',
        retryable: false,
        kind: ScannerErrorKind.unsupported,
      );
    }

    final request = http.MultipartRequest('POST', Uri.parse(_rawEndpoint));
    request.headers['Accept'] = 'application/json';
    if (_accessToken.isNotEmpty) {
      request.headers['x-scanner-token'] = _accessToken;
    }
    try {
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      );
    } on FormatException {
      throw const ScannerException(
        'That image format is not supported. Choose a JPEG, PNG, GIF, or WebP photo.',
        retryable: false,
        kind: ScannerErrorKind.unsupported,
      );
    }

    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 180));
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode, text);
      }
      return parseScanResponse(text);
    } on TimeoutException {
      throw const ScannerException(
        'Nouri took too long to analyze this photo. The hosted scanner may be waking up. Try again in a moment, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.network,
      );
    } on http.ClientException {
      throw const ScannerException(
        'Cannot reach Nouri’s scanner. Check your internet connection and try again, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.network,
      );
    } on ScannerException {
      rethrow;
    } catch (_) {
      throw const ScannerException(
        'Nouri could not complete the scan. Check your connection and try again, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.network,
      );
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }

  static (String? detail, String? reason) _parseErrorBody(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final rawDetail = decoded['detail'];
        if (rawDetail is String) {
          final reason = decoded['rejection_reason'] is String
              ? (decoded['rejection_reason'] as String).trim().toLowerCase()
              : null;
          return (_safeDetail(rawDetail), reason);
        }
        if (rawDetail is Map) {
          final msg = rawDetail['message'] is String
              ? _safeDetail(rawDetail['message'] as String)
              : null;
          final reason = rawDetail['reason'] is String
              ? (rawDetail['reason'] as String).trim().toLowerCase()
              : null;
          return (msg, reason);
        }
      }
    } catch (_) {
      // Ignore non-JSON or malformed error bodies.
    }
    return (null, null);
  }

  static String? _safeDetail(String value) {
    final cleaned = value
        .replaceAll(RegExp('[\\x00-\\x1F\\x7F]'), ' ')
        .replaceAll(RegExp('\\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > 220 ? cleaned.substring(0, 220) : cleaned;
  }

  static ScannerException _statusError(int status, String body) {
    final (detail, reason) = _parseErrorBody(body);
    if (status == 401 || status == 403) {
      return const ScannerException(
        'AI scanning isn’t available for this app right now. You can add the food manually.',
        retryable: false,
        kind: ScannerErrorKind.unavailable,
      );
    }
    if (status == 413) {
      return const ScannerException(
        'That photo is too large for Nouri. Choose a smaller photo or add the food manually.',
        retryable: false,
        kind: ScannerErrorKind.unsupported,
      );
    }
    if (status == 415) {
      return const ScannerException(
        'That image format is not supported. Choose a JPEG, PNG, GIF, or WebP photo.',
        retryable: false,
        kind: ScannerErrorKind.unsupported,
      );
    }
    if (status == 422) {
      return _classifyRejection(detail, reason);
    }
    if (status == 429) {
      return const ScannerException(
        'Nouri is handling a lot of scans right now. Try again in a moment, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.unavailable,
      );
    }
    if (status == 504) {
      return ScannerException(
        detail ??
            'Nouri took too long to analyze this photo. Try again in a moment, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.network,
      );
    }
    if (status >= 500) {
      return ScannerException(
        detail ??
            'Nouri’s scanner is temporarily unavailable. Try again in a moment, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.unavailable,
      );
    }
    return ScannerException(
      detail ??
          'Nouri could not analyze that photo. Try again or add the food manually.',
      retryable: true,
      kind: ScannerErrorKind.invalid,
    );
  }

  static ScannerException _classifyRejection(String? detail, String? reason) {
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
        ? ScannerService._safeDetail(decoded['clarification'] as String)
        : null;
    throw ScannerService._classifyRejection(clarification, reason);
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

bool isSupportedImageMime(String? mimeType) => const <String>{
      'image/jpeg',
      'image/png',
      'image/gif',
      'image/webp',
    }.contains(mimeType);
