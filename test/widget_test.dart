import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrolens/main.dart';
import 'package:macrolens/models/food.dart';
import 'package:macrolens/models/health_profile.dart';
import 'package:macrolens/models/meal_entry.dart';
import 'package:macrolens/screens/scanner_screen.dart';
import 'package:macrolens/services/local_store.dart';
import 'package:macrolens/services/scanner_service.dart';
import 'package:macrolens/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2dIAAAAASUVORK5CYII=',
);

HealthProfile completedProfile() => HealthProfile()
  ..name = 'Ada'
  ..age = 30
  ..height = 180
  ..weight = 80
  ..activity = 1.55
  ..goal = 'Maintain weight'
  ..formulaSetting = 'Male';

Future<void> configurePhone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpApp(
  WidgetTester tester, {
  ScannerService? scannerService,
}) async {
  await tester.pumpWidget(MacroLensApp(scannerService: scannerService));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'Acceptance 1: sign in, complete profile, restart app, session and profile restored without storing raw password',
      (tester) async {
    await configurePhone(tester);
    await pumpApp(tester);

    expect(find.text('Sign in to MacroLens'), findsOneWidget);
    final loginFields = find.byType(TextFormField);
    expect(loginFields, findsNWidgets(2));
    await tester.enterText(loginFields.at(0), 'demo@example.com');
    await tester.enterText(loginFields.at(1), 'SuperSecretPass99');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Set up your profile'), findsOneWidget);
    final setupFields = find.byType(TextFormField);
    expect(setupFields, findsNWidgets(4));
    await tester.enterText(setupFields.at(0), 'Ada');
    await tester.enterText(setupFields.at(1), '30');
    await tester.enterText(setupFields.at(2), '180');
    await tester.enterText(setupFields.at(3), '80');
    await tester.tap(find.widgetWithText(FilledButton, 'Save profile'));
    await tester.pumpAndSettle();

    expect(find.text('DAILY ENERGY'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(LocalStore.demoSessionKey), isTrue);
    // Verify no raw password was ever stored in SharedPreferences.
    for (final key in prefs.getKeys()) {
      expect(prefs.get(key).toString(), isNot(contains('SuperSecretPass99')));
    }

    // Close and reopen app.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpApp(tester);

    expect(find.text('Sign in to MacroLens'), findsNothing);
    expect(find.text('Set up your profile'), findsNothing);
    expect(find.text('DAILY ENERGY'), findsOneWidget);
    expect(find.textContaining('Ada'), findsOneWidget);
  });

  testWidgets(
      'Acceptance 2: Add food for yesterday lunch offline -> Log food -> appears once under yesterday lunch; today unaffected',
      (tester) async {
    await configurePhone(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(completedProfile().toJson()),
    });
    await pumpApp(tester);

    // Navigate to Yesterday on Today tab.
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Yesterday'), findsWidgets);

    // Tap "Add food to Lunch" for yesterday.
    await tester.tap(find.byTooltip('Add food to Lunch'));
    await tester.pumpAndSettle();

    // Scanner opens carrying Yesterday · Lunch.
    expect(find.text('Scan food'), findsOneWidget);
    expect(find.textContaining('Yesterday · Lunch'), findsOneWidget);

    // Enter a catalog food offline from the Scanner section.
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('White rice, cooked').first);
    await tester.pumpAndSettle();

    // Tap "Log food" (final action for manual input on Scanner).
    final logBtn = find.widgetWithText(FilledButton, 'Log food');
    await tester.ensureVisible(logBtn);
    await tester.tap(logBtn);
    await tester.pumpAndSettle();

    // Confirm entry appears ONCE under Yesterday's Lunch.
    expect(find.text('White rice, cooked'), findsOneWidget);
    expect(find.text('1 item logged'), findsOneWidget);
    expect(find.textContaining('130 of'), findsOneWidget);

    // Navigate back to Today and confirm today's totals are unaffected (0 kcal).
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(find.text('White rice, cooked'), findsNothing);
    expect(find.text('0 items logged'), findsOneWidget);
    expect(find.textContaining('0 of'), findsOneWidget);
  });

  testWidgets(
      'Acceptance 3: Scan food photo, review grams & all 4 macros, adjust portion, preview agrees with saved entry',
      (tester) async {
    await configurePhone(tester);
    final savedEntries = <MealEntry>[];
    final mockClient = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'food_detected': true,
          'items': [
            {
              'food_name': 'Grilled chicken breast',
              'confidence': 0.85,
              'portion_guess_g': 120,
              'portion_low_g': 95,
              'portion_high_g': 150,
              'is_packaged': false,
              'nutrition_per_100g': {
                'calories_kcal': 165,
                'protein_g': 31,
                'carbs_g': 0,
                'fat_g': 3.6,
              },
            },
          ],
          'clarification': '',
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    final service = ScannerService(
      endpoint: 'https://scanner.example.test/api/analyze',
      accessToken: 'tok',
      client: mockClient,
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ScannerScreen(
            onAdd: savedEntries.add,
            scannerService: service,
            initialPhotoBytes: Uint8List.fromList(_samplePng),
            initialPhotoName: 'chicken.png',
            initialPhotoMime: 'image/png',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap "Scan with Nouri". Must NOT auto-save.
    await tester.tap(find.widgetWithText(FilledButton, 'Scan with Nouri'));
    await tester.pumpAndSettle();
    expect(savedEntries, isEmpty);

    // Check plain-language estimate wording ("About 120 g") and all 4 macros.
    expect(find.text('About 120 g'), findsWidgets);
    expect(find.textContaining('95–150 g'), findsOneWidget);
    expect(find.text('Calories'), findsOneWidget);
    expect(find.text('Protein'), findsOneWidget);
    expect(find.text('Carbs'), findsOneWidget);
    expect(find.text('Fat'), findsOneWidget);
    expect(find.text('198'), findsOneWidget); // 165 * 1.2 = 198 kcal

    // Change portion to 200 g -> preview must update immediately (330 kcal, 62.0 g protein, 0.0 g carbs, 7.2 g fat).
    final portionField = find.widgetWithText(TextFormField, 'Portion');
    await tester.enterText(portionField, '200');
    await tester.pumpAndSettle();
    expect(find.text('330'), findsOneWidget);
    expect(find.text('62.0'), findsOneWidget);
    expect(find.text('0.0'), findsOneWidget);
    expect(find.text('7.2'), findsOneWidget);
    expect(savedEntries, isEmpty);

    // Double-tap "Log food" -> saves EXACTLY ONE entry agreeing with preview.
    final logBtn = find.widgetWithText(FilledButton, 'Log food');
    await tester.scrollUntilVisible(
      logBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(logBtn);
    await tester.tap(logBtn, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(savedEntries, hasLength(1));
    final entry = savedEntries.single;
    expect(entry.grams, 200);
    expect(entry.kcal, closeTo(330, 0.01));
    expect(entry.protein, closeTo(62.0, 0.01));
    expect(entry.carbs, closeTo(0.0, 0.01));
    expect(entry.fat, closeTo(7.2, 0.01));
  });

  testWidgets(
      'Acceptance 4: Non-food photo produces no macros, no log entry, and offers retake or manual entry',
      (tester) async {
    await configurePhone(tester);
    final savedEntries = <MealEntry>[];
    final mockClient = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'detail':
              'Nouri scans food and drinks only. Try a clear photo of your meal or add the food manually.',
          'rejection_reason': 'non_food',
        }),
        422,
        headers: {'content-type': 'application/json'},
      ),
    );
    final service = ScannerService(
      endpoint: 'https://scanner.example.test/api/analyze',
      accessToken: 'tok',
      client: mockClient,
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ScannerScreen(
            onAdd: savedEntries.add,
            scannerService: service,
            initialPhotoBytes: Uint8List.fromList(_samplePng),
            initialPhotoName: 'keyboard.png',
            initialPhotoMime: 'image/png',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Scan with Nouri'));
    await tester.pumpAndSettle();

    expect(savedEntries, isEmpty);
    expect(find.text('Calories'), findsNothing);
    expect(find.text('Protein'), findsNothing);
    expect(find.text('Log food'), findsNothing);
    expect(find.text('Retake photo'), findsOneWidget);
    expect(find.text('Add food manually'), findsWidgets);
  });

  testWidgets(
      'Acceptance 5a: Food logged notice with Undo disappears automatically after 3 seconds without a swipe',
      (tester) async {
    await configurePhone(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(completedProfile().toJson()),
    });
    await pumpApp(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Banana');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Banana').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Food logged'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Advance past 3 seconds WITHOUT swiping -> must disappear automatically.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Food logged'), findsNothing);
    expect(find.text('Banana'), findsOneWidget);
  });

  testWidgets(
      'Acceptance 5b: Undo before 3 seconds removes ONLY the exact entry just saved and updates totals',
      (tester) async {
    await configurePhone(tester);
    final store = LocalStore();
    await store.saveSignedIn(true);
    await store.saveProfile(completedProfile());
    await store.saveLog(<MealEntry>[
      MealEntry(
        id: 'existing-banana',
        food: const Food('Banana', 89, 1.1, 22.8, .3, ['banana']),
        grams: 100,
        category: 'Breakfast',
        date: DateTime.now(),
      ),
    ]);
    await pumpApp(tester);
    expect(find.text('1 item logged'), findsOneWidget);

    // Log a second Banana so there are two identical foods.
    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Banana');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Banana').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('2 items logged'), findsOneWidget);
    expect(find.text('Food logged'), findsOneWidget);

    // Tap Undo within 3 seconds -> removes ONLY the new entry; original stays.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('1 item logged'), findsOneWidget);
    expect(find.text('Banana'), findsOneWidget);
  });

  testWidgets('Acceptance 5c: Food logged notice supports swipe dismissal',
      (tester) async {
    await configurePhone(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(completedProfile().toJson()),
    });
    await pumpApp(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Banana');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Banana').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Food logged'), findsOneWidget);
    await tester.drag(find.text('Food logged'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Food logged'), findsNothing);
    expect(find.text('Banana'), findsOneWidget);
  });

  testWidgets(
      'Custom food from label: 8 g protein per 40 g serving -> 60 g eaten shows 12.0 g in preview and saved entry',
      (tester) async {
    await configurePhone(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(completedProfile().toJson()),
    });
    await pumpApp(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom / label'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(7));
    await tester.enterText(fields.at(0), 'Granola cluster');
    await tester.enterText(fields.at(1), '40');
    await tester.enterText(fields.at(2), '180');
    await tester.enterText(fields.at(3), '8');
    await tester.enterText(fields.at(4), '22');
    await tester.enterText(fields.at(5), '6');
    await tester.enterText(fields.at(6), '60');
    await tester.pumpAndSettle();

    // Preview shows 270 kcal and 12.0 g protein.
    expect(find.text('270'), findsOneWidget);
    expect(find.text('12.0'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
    await tester.pumpAndSettle();

    expect(find.text('Granola cluster'), findsOneWidget);
    expect(find.textContaining('P 12.0'), findsOneWidget);
    expect(find.textContaining('270 kcal'), findsWidgets);
  });

  testWidgets('Editing an existing entry updates totals immediately',
      (tester) async {
    await configurePhone(tester);
    final store = LocalStore();
    await store.saveSignedIn(true);
    await store.saveProfile(completedProfile());
    await store.saveLog(<MealEntry>[
      MealEntry(
        id: 'rice-1',
        food: const Food('White rice, cooked', 130, 2.7, 28.2, .3, ['rice']),
        grams: 100,
        category: 'Lunch',
        date: DateTime.now(),
      ),
    ]);
    await pumpApp(tester);

    expect(find.textContaining('130 of'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit White rice, cooked'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '200');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(find.textContaining('260 of'), findsOneWidget);
  });

  testWidgets(
      'Under-18 profile hides daily targets, allows logging, and keeps plain language',
      (tester) async {
    await configurePhone(tester);
    final teen = HealthProfile()
      ..name = 'Sam'
      ..age = 16
      ..height = 165
      ..weight = 55
      ..activity = 1.2;
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(teen.toJson()),
    });
    await pumpApp(tester);

    expect(find.text('Today’s energy'), findsOneWidget);
    expect(find.textContaining('0 kcal logged today'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Daily goals aren’t available'), findsOneWidget);
    expect(find.text('DAILY CALORIE GOAL'), findsNothing);
    expect(find.textContaining('Mifflin'), findsNothing);
    expect(find.textContaining('BMR'), findsNothing);

    // Teen can still log food independently of target calculation.
    await tester.tap(find.byIcon(Icons.document_scanner_outlined));
    await tester.pumpAndSettle();
    expect(find.textContaining('http://'), findsNothing);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.textContaining('confidence'), findsNothing);

    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Apple');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apple').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
    await tester.pumpAndSettle();

    expect(find.text('Apple'), findsOneWidget);
    expect(find.textContaining('52 kcal logged today'), findsOneWidget);
  });

  testWidgets('Forgot password and registration flows work as designed',
      (tester) async {
    await configurePhone(tester);
    await pumpApp(tester);

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'demo@example.com');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No reset email was sent'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Back to sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    final createBtn = find.widgetWithText(FilledButton, 'Create my account');
    expect(tester.widget<FilledButton>(createBtn).onPressed, isNull);
    await tester.enterText(find.byType(TextFormField).at(0), 'Alex Smith');
    await tester.enterText(find.byType(TextFormField).at(1), 'alex@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(createBtn).onPressed, isNotNull);
  });

  testWidgets(
      'Upgrades: offline portion guide, serving multiplier chips, and recent foods work end-to-end',
      (tester) async {
    await configurePhone(tester);
    final store = LocalStore();
    await store.saveSignedIn(true);
    await store.saveProfile(completedProfile());
    await store.saveLog(<MealEntry>[
      MealEntry(
        id: 'recent-1',
        food: const Food(
          'White rice, cooked',
          130,
          2.7,
          28.2,
          0.3,
          ['rice'],
          id: 'white_rice',
          servingGrams: 158,
          servingLabel: '1 cup',
        ),
        grams: 158,
        category: 'Lunch',
        date: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ]);
    await pumpApp(tester);

    // Open Scanner -> Manual entry -> Choose food shows RECENTLY LOGGED.
    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a food'));
    await tester.pumpAndSettle();
    expect(find.text('RECENTLY LOGGED'), findsOneWidget);

    await tester.tap(find.text('White rice, cooked').first);
    await tester.pumpAndSettle();

    // Tap ½× serving chip -> 79 g (130 * 0.79 = 102.7 -> 103 kcal).
    await tester.tap(find.text('½× (79 g)'));
    await tester.pumpAndSettle();
    expect(find.text('103'), findsOneWidget);

    // Open Portion guide and apply Palm cue (~90 g).
    await tester.tap(find.text('Portion guide'));
    await tester.pumpAndSettle();
    expect(find.text('No-scale portion guide'), findsOneWidget);
    await tester.tap(find.text('Palm of your hand'));
    await tester.pumpAndSettle();
    expect(find.text('90 g'), findsOneWidget);
  });

  testWidgets(
      'Upgrades: Profile weight check-in updates daily targets, records history, and persists',
      (tester) async {
    await configurePhone(tester);
    final profile = completedProfile()
      ..recordWeight(82.0, at: DateTime.now().subtract(const Duration(days: 35)))
      ..recordWeight(80.0, at: DateTime.now().subtract(const Duration(days: 31)));
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(profile.toJson()),
    });
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Weight check-in'), findsOneWidget);
    expect(find.text('Check-in due'), findsOneWidget);
    expect(find.text('2,759'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Update weight'));
    await tester.pumpAndSettle();
    expect(find.text('Update current weight'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '75');
    await tester.tap(find.widgetWithText(FilledButton, 'Save weight'));
    await tester.pumpAndSettle();

    // New BMR for 75 kg male -> 1730 * 1.55 = 2681.5 -> 2,682 kcal.
    expect(find.text('2,682'), findsOneWidget);
    expect(find.text('75.0'), findsOneWidget);
    expect(find.text('Check-in due'), findsNothing);

    // Verify persistence across app restart.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('2,682'), findsOneWidget);
    expect(find.text('75.0'), findsOneWidget);
  });

  testWidgets('Upgrades: Scanner shows animated scan beam while Nouri analyzes',
      (tester) async {
    await configurePhone(tester);
    final completer = Completer<http.Response>();
    final mockClient = MockClient((_) => completer.future);
    final service = ScannerService(
      endpoint: 'https://scanner.example.test/api/analyze',
      accessToken: 'tok',
      client: mockClient,
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ScannerScreen(
            onAdd: (_) {},
            scannerService: service,
            initialPhotoBytes: Uint8List.fromList(_samplePng),
            initialPhotoName: 'chicken.png',
            initialPhotoMime: 'image/png',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Scan with Nouri'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Nouri scanning'), findsOneWidget);
    expect(find.text('Estimating food and portion…'), findsOneWidget);

    completer.complete(
      http.Response(
        jsonEncode({
          'food_detected': true,
          'items': [
            {
              'food_name': 'Banana',
              'confidence': 0.9,
              'portion_guess_g': 118,
              'portion_low_g': 95,
              'portion_high_g': 142,
              'is_packaged': false,
              'nutrition_per_100g': {
                'calories_kcal': 89,
                'protein_g': 1.1,
                'carbs_g': 22.8,
                'fat_g': 0.3,
              },
            },
          ],
          'clarification': '',
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nouri scanning'), findsNothing);
    expect(find.text('About 118 g'), findsWidgets);
  });
}
