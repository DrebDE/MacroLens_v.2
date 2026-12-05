import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrolens/data/core_foods.dart';
import 'package:macrolens/main.dart';
import 'package:macrolens/models/food.dart';
import 'package:macrolens/models/health_profile.dart';
import 'package:macrolens/models/legal_section.dart';
import 'package:macrolens/models/meal_entry.dart';
import 'package:macrolens/models/scan_estimate.dart';
import 'package:macrolens/screens/edit_entry_screen.dart';
import 'package:macrolens/screens/food_log_screen.dart';
import 'package:macrolens/screens/food_picker_screen.dart';
import 'package:macrolens/screens/forgot_password_screen.dart';
import 'package:macrolens/screens/legal_screen.dart';
import 'package:macrolens/screens/login_screen.dart';
import 'package:macrolens/screens/manual_add_screen.dart';
import 'package:macrolens/screens/profile_editor_screen.dart';
import 'package:macrolens/screens/profile_screen.dart';
import 'package:macrolens/screens/scanner_screen.dart';
import 'package:macrolens/screens/today_screen.dart';
import 'package:macrolens/services/local_store.dart';
import 'package:macrolens/theme/app_theme.dart';
import 'package:macrolens/widgets/portion_guide_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

HealthProfile adultProfile() => HealthProfile()
  ..name = 'Alexandra Montgomery'
  ..age = 34
  ..height = 181
  ..weight = 84.5
  ..activity = 1.55
  ..goal = 'Lose weight'
  ..goalWeight = 78
  ..formulaSetting = 'Female'
  ..recordWeight(86.2, at: DateTime(2026, 9, 1))
  ..recordWeight(85.4, at: DateTime(2026, 10, 1))
  ..recordWeight(84.5, at: DateTime(2026, 10, 15));

HealthProfile teenProfile() => HealthProfile()
  ..name = 'Sam'
  ..age = 16
  ..height = 165
  ..weight = 55
  ..activity = 1.2;

List<MealEntry> sampleEntries() {
  final today = DateTime.now();
  return <MealEntry>[
    MealEntry(
      food: coreCatalog.first,
      grams: 180,
      category: 'Lunch',
      date: today,
    ),
    MealEntry(
      food: const Food(
        'A very long custom food name that should wrap cleanly instead of overflowing',
        220,
        12,
        24,
        8,
        <String>['custom'],
        source: FoodSource.custom,
      ),
      grams: 1234,
      category: 'Dinner',
      date: today,
    ),
  ];
}

Future<void> pumpSurface(
  WidgetTester tester,
  Widget page, {
  bool pageIsScaffold = false,
  double width = 320,
  double height = 700,
  double textScale = 1.35,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: pageIsScaffold ? page : Scaffold(body: page),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> scrollToBottom(WidgetTester tester) async {
  final list = find.byType(ListView);
  final scrollable = find.byType(Scrollable);
  if (list.evaluate().isNotEmpty) {
    await tester.drag(list.first, const Offset(0, -1800));
  } else if (scrollable.evaluate().isNotEmpty) {
    await tester.drag(scrollable.first, const Offset(0, -1800));
  } else {
    return;
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Today fits narrow phone at enlarged text with no overflow',
      (tester) async {
    await pumpSurface(
      tester,
      TodayScreen(
        day: DateTime.now(),
        entries: sampleEntries(),
        profile: adultProfile(),
        onDay: (_) {},
        onAddFood: (_, {meal}) {},
        onEdit: (_) {},
        onRemove: (_) {},
        onShowLog: () {},
      ),
    );
    await scrollToBottom(tester);
  });

  testWidgets('Food log fits narrow phone at enlarged text with no overflow',
      (tester) async {
    await pumpSurface(
      tester,
      FoodLogScreen(
        day: DateTime.now(),
        entries: sampleEntries(),
        profile: adultProfile(),
        onDay: (_) {},
        onAddFood: (_, {meal}) {},
        onEdit: (_) {},
        onRemove: (_) {},
      ),
    );
    await scrollToBottom(tester);
  });

  testWidgets('Profile fits narrow phone at enlarged text', (tester) async {
    await pumpSurface(
      tester,
      ProfileScreen(
        profile: adultProfile(),
        onSaved: (_) async {},
        onSignOut: () {},
        onClearHistory: () async {},
        hasHistory: true,
      ),
    );
    await scrollToBottom(tester);
  });

  testWidgets('Under-18 profile fits without target cards', (tester) async {
    await pumpSurface(
      tester,
      ProfileScreen(
        profile: teenProfile(),
        onSaved: (_) async {},
        onSignOut: () {},
        onClearHistory: () async {},
        hasHistory: false,
      ),
      height: 1200,
    );
    expect(find.text('Daily goals aren’t available'), findsOneWidget);
    expect(find.text('DAILY CALORIE GOAL'), findsNothing);
    await scrollToBottom(tester);
  });

  testWidgets(
      'Scanner review stacks portion & unit vertically and keeps Log food reachable on 320px at 1.35x text',
      (tester) async {
    const estimate = ScanEstimate(
      foodName: 'Grilled chicken breast',
      confidence: .82,
      portionGuessG: 120,
      portionLowG: 95,
      portionHighG: 150,
      aiFood: Food(
        'Grilled chicken breast',
        165,
        31,
        0,
        3.6,
        <String>['chicken'],
        source: FoodSource.aiEstimate,
      ),
    );
    await pumpSurface(
      tester,
      ScannerScreen(
        onAdd: (_) {},
        initialEstimate: estimate,
        initialFood: coreCatalog[1],
      ),
      width: 320,
      height: 700,
      textScale: 1.35,
    );

    final list = find.byType(ListView).first;
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Confirm Portion and Unit fields are stacked vertically when space is tight.
    final portionFinder = find.widgetWithText(TextFormField, 'Portion');
    final unitFinder = find.byKey(const ValueKey<String>('scan_unit_grams'));
    await tester.ensureVisible(portionFinder);
    await tester.pumpAndSettle();
    final portionRect = tester.getRect(portionFinder);
    final unitRect = tester.getRect(unitFinder);
    expect(unitRect.top, greaterThanOrEqualTo(portionRect.bottom - 1));

    // Confirm Log food button is reachable and unobscured.
    final logBtn = find.widgetWithText(FilledButton, 'Log food');
    await tester.scrollUntilVisible(logBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(logBtn, findsOneWidget);
    expect(tester.getRect(logBtn).right, lessThanOrEqualTo(320));
    expect(find.textContaining('About 120 g'), findsWidgets);
    expect(find.textContaining('confidence'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Manual entry & Edit entry fit narrow phone at 1.35x text',
      (tester) async {
    await pumpSurface(
      tester,
      ManualAddScreen(day: DateTime.now(), initialMeal: 'Lunch'),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom / label'));
    await tester.pumpAndSettle();
    await scrollToBottom(tester);

    await pumpSurface(
      tester,
      EditEntryScreen(entry: sampleEntries().first),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);
  });

  testWidgets('Auth, picker, legal, and profile editor fit narrow phone',
      (tester) async {
    await pumpSurface(
      tester,
      FoodPickerScreen(
        aiEstimate: const Food(
          'Nouri mixed dish estimate',
          150,
          8,
          18,
          5,
          <String>['dish'],
          source: FoodSource.aiEstimate,
        ),
      ),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);

    await pumpSurface(
      tester,
      ProfileEditorScreen(profile: adultProfile(), onSave: (_) async {}),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);

    await pumpSurface(
      tester,
      LoginScreen(onContinue: (_) async {}),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);

    await pumpSurface(
      tester,
      const ForgotPasswordScreen(),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);

    await pumpSurface(
      tester,
      const LegalScreen(kind: LegalKind.privacy),
      pageIsScaffold: true,
    );
    await scrollToBottom(tester);
  });

  testWidgets('Full 4-tab navigation fits 320px at 1.3x text without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: jsonEncode(adultProfile().toJson()),
    });
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await tester.pumpWidget(const MacroLensApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.document_scanner_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.restaurant_menu_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offline portion guide fits 320px at 1.35x text without overflow',
      (tester) async {
    double? picked;
    await pumpSurface(
      tester,
      Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () => showPortionGuide(
              context,
              onPickGrams: (g) => picked = g,
            ),
            child: const Text('Open guide'),
          ),
        ),
      ),
      width: 320,
      height: 700,
      textScale: 1.35,
    );
    await tester.tap(find.text('Open guide'));
    await tester.pumpAndSettle();
    expect(find.text('No-scale portion guide'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final sheetScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Palm of your hand'),
      120,
      scrollable: sheetScrollable,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Palm of your hand'));
    await tester.pumpAndSettle();
    expect(picked, 90);
    expect(tester.takeException(), isNull);
  });
}
