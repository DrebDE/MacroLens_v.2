import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/scan_estimate.dart';
import 'image_preparer.dart';
import 'scanner_response_parser.dart';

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
          return (safeScannerDetail(rawDetail), reason);
        }
        if (rawDetail is Map) {
          final msg = rawDetail['message'] is String
              ? safeScannerDetail(rawDetail['message'] as String)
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
      return classifyScanRejection(detail, reason);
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
}
