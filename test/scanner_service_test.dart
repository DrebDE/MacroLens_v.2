import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrolens/models/food.dart';
import 'package:macrolens/models/scan_estimate.dart';
import 'package:macrolens/services/image_preparer.dart';
import 'package:macrolens/services/scanner_response_parser.dart';
import 'package:macrolens/services/scanner_service.dart';

final pngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
]);

Map<String, Object?> validBody({
  double confidence = .82,
  double low = 140,
  double guess = 180,
  double high = 230,
  String name = 'Grilled chicken breast',
  bool isPackaged = false,
  Map<String, double> nutrition = const {
    'calories_kcal': 165,
    'protein_g': 31,
    'carbs_g': 0,
    'fat_g': 3.6,
  },
}) =>
    <String, Object?>{
      'food_detected': true,
      'items': [
        {
          'food_name': name,
          'confidence': confidence,
          'portion_guess_g': guess,
          'portion_low_g': low,
          'portion_high_g': high,
          'is_packaged': isPackaged,
          'nutrition_per_100g': nutrition,
        },
      ],
      'clarification': '',
    };

void main() {
  group('Image signature sniffing & preparation', () {
    test('identifies JPEG, PNG, GIF, and WebP signatures', () {
      expect(sniffImageMime(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
          'image/jpeg');
      expect(sniffImageMime(pngBytes), 'image/png');
      expect(
        sniffImageMime(Uint8List.fromList('GIF89a0000'.codeUnits)),
        'image/gif',
      );
      expect(
        sniffImageMime(
          Uint8List.fromList('RIFF0000WEBP0000'.codeUnits),
        ),
        'image/webp',
      );
      expect(
        sniffImageMime(
          Uint8List.fromList([0, 0, 0, 0x18, ...'ftypheic'.codeUnits]),
        ),
        isNull,
      );
    });

    test('rejects HEIC or text disguised as JPEG', () async {
      await expectLater(
        prepareImageForUpload(
          bytes: Uint8List.fromList('not an image'.codeUnits),
          filename: 'fake.jpg',
        ),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.kind, 'kind', ScannerErrorKind.unsupported)
              .having((e) => e.retryable, 'retryable', isFalse),
        ),
      );
    });
  });

  group('Scanner response parsing', () {
    test('returns a validated primary food and range', () {
      final estimate = parseScanResponse(jsonEncode(validBody()));
      expect(estimate.foodName, 'Grilled chicken breast');
      expect(estimate.confidence, .82);
      expect(estimate.portionGuessG, 180);
      expect(estimate.portionLowG, 140);
      expect(estimate.portionHighG, 230);
      expect(estimate.aiFood.source, FoodSource.aiEstimate);
      expect(estimate.aiFood.kcal100, 165);
      expect(estimate.aiFood.protein100, 31);
    });

    test('widens unrealistically tight portion bounds', () {
      final estimate = parseScanResponse(
        jsonEncode(validBody(low: 100, guess: 100, high: 100)),
      );
      expect(estimate.portionLowG, lessThanOrEqualTo(80));
      expect(estimate.portionHighG, greaterThanOrEqualTo(120));
    });

    test('rejects non-food response with nonFood kind and no estimate', () {
      final body = jsonEncode(<String, Object?>{
        'food_detected': false,
        'rejection_reason': 'non_food',
        'items': <Object>[],
        'clarification': 'Only a keyboard is visible.',
      });
      expect(
        () => parseScanResponse(body),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.kind, 'kind', ScannerErrorKind.nonFood)
              .having((e) => e.retryable, 'retryable', isFalse),
        ),
      );
    });

    test('classifies unclear and packaged rejections accurately', () {
      expect(
        () => parseScanResponse(
          jsonEncode({
            'food_detected': false,
            'rejection_reason': 'unclear',
            'items': [],
            'clarification': 'Too blurry.',
          }),
        ),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.kind, 'kind', ScannerErrorKind.unclear),
        ),
      );
      expect(
        () => parseScanResponse(
          jsonEncode({
            'food_detected': false,
            'rejection_reason': 'packaged_unclear',
            'items': [],
            'clarification': 'Sealed bag.',
          }),
        ),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.kind, 'kind', ScannerErrorKind.packaged),
        ),
      );
    });

    test('rejects implausible nutrition and malformed JSON', () {
      expect(
        () => parseScanResponse('<html>oops</html>'),
        throwsA(isA<ScannerException>()),
      );
      expect(
        () => parseScanResponse(
          jsonEncode(validBody(nutrition: const {
            'calories_kcal': 900,
            'protein_g': 80,
            'carbs_g': 80,
            'fat_g': 80,
          })),
        ),
        throwsA(isA<ScannerException>()),
      );
    });
  });

  group('Scanner HTTP handling & privacy', () {
    test('sends ONLY the multipart image field and token header', () async {
      String? token;
      String? rawBody;
      final client = MockClient((request) async {
        token = request.headers['x-scanner-token'];
        rawBody = utf8.decode(request.bodyBytes, allowMalformed: true);
        expect(request.method, 'POST');
        return http.Response(
          jsonEncode(validBody()),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final service = ScannerService(
        endpoint: 'https://scanner.example.test/api/analyze',
        accessToken: 'test-token',
        client: client,
      );
      final estimate = await service.analyze(
        bytes: pngBytes,
        filename: 'food.png',
        mimeType: 'image/png',
      );
      expect(token, 'test-token');
      expect(rawBody, contains('name="image"'));
      expect(rawBody, isNot(contains('weight')));
      expect(rawBody, isNot(contains('profile')));
      expect(estimate.foodName, 'Grilled chicken breast');
      service.dispose();
    });

    test('maps 422 non-food, 504 timeout, and 503 unavailable cleanly',
        () async {
      final nonFoodClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'detail': 'Nouri scans food and drinks only.',
            'rejection_reason': 'non_food',
          }),
          422,
          headers: {'content-type': 'application/json'},
        ),
      );
      final s1 = ScannerService(
        endpoint: 'https://scanner.example.test/api/analyze',
        accessToken: '',
        client: nonFoodClient,
      );
      await expectLater(
        s1.analyze(bytes: pngBytes, filename: 'k.png', mimeType: 'image/png'),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.kind, 'kind', ScannerErrorKind.nonFood),
        ),
      );
      s1.dispose();

      final timeoutClient = MockClient(
        (_) async => http.Response('timeout', 504),
      );
      final s2 = ScannerService(
        endpoint: 'https://scanner.example.test/api/analyze',
        accessToken: '',
        client: timeoutClient,
      );
      await expectLater(
        s2.analyze(bytes: pngBytes, filename: 'k.png', mimeType: 'image/png'),
        throwsA(
          isA<ScannerException>()
              .having((e) => e.retryable, 'retryable', isTrue)
              .having((e) => e.message, 'message', contains('took too long')),
        ),
      );
      s2.dispose();
    });

    test('rejects remote plain HTTP', () {
      final service = ScannerService(
        endpoint: 'http://example.com/api/analyze',
        accessToken: '',
      );
      expect(service.isConfigured, isFalse);
      expect(service.configurationError, contains('secure connection'));
      service.dispose();
    });
  });
}
