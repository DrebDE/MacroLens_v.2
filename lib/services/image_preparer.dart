import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/scan_estimate.dart';

const int maxUploadImageBytes = 15 * 1024 * 1024;
const int targetMaxImageDimension = 1600;
const int resizeTriggerBytes = 1200 * 1024;

bool isSupportedImageMime(String? mimeType) => const <String>{
      'image/jpeg',
      'image/png',
      'image/gif',
      'image/webp',
    }.contains(mimeType);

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
