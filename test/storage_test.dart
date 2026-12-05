import 'package:flutter_test/flutter_test.dart';
import 'package:macrolens/models/food.dart';
import 'package:macrolens/models/health_profile.dart';
import 'package:macrolens/models/meal_entry.dart';
import 'package:macrolens/services/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('round-trips demo session, profile, meal entries, and custom foods',
      () async {
    final store = LocalStore();
    await store.saveSignedIn(true);
    await store.saveProfile(
      HealthProfile()
        ..name = 'Ada'
        ..age = 31
        ..height = 172
        ..weight = 68.5
        ..activity = 1.375
        ..goal = 'Lose weight'
        ..goalWeight = 65
        ..formulaSetting = 'Female',
    );
    final rice = MealEntry(
      id: 'entry-1',
      food: const Food('White rice, cooked', 130, 2.7, 28.2, .3, ['rice']),
      grams: 150,
      category: 'Lunch',
      date: DateTime(2026, 11, 6, 12, 30),
    );
    final ai = MealEntry(
      id: 'entry-2',
      food: const Food(
        'Nouri dish',
        120,
        8,
        10,
        4,
        ['Nouri dish'],
        source: FoodSource.aiEstimate,
      ),
      grams: 220,
      category: 'Dinner',
      date: DateTime(2026, 11, 6, 19, 10),
    );
    await store.saveLog(<MealEntry>[rice, ai]);
    final custom = Food.fromServing(
      name: 'Protein oats',
      servingGrams: 40,
      calories: 160,
      protein: 8,
      carbs: 22,
      fat: 4,
    )!;
    await store.saveCustomFoods(<Food>[custom]);

    final data = await LocalStore().load();
    expect(data.signedIn, isTrue);
    expect(data.profile.name, 'Ada');
    expect(data.profile.age, 31);
    expect(data.profile.height, 172);
    expect(data.profile.weight, 68.5);
    expect(data.profile.activity, 1.375);
    expect(data.profile.goal, 'Lose weight');
    expect(data.profile.goalWeight, 65);
    expect(data.profile.formulaSetting, 'Female');
    expect(data.entries, hasLength(2));
    expect(data.entries[0].id, 'entry-1');
    expect(data.entries[0].food.name, 'White rice, cooked');
    expect(data.entries[0].grams, 150);
    expect(data.entries[0].category, 'Lunch');
    expect(data.entries[1].id, 'entry-2');
    expect(data.entries[1].food.source, FoodSource.aiEstimate);
    expect(data.customFoods, hasLength(1));
    expect(data.customFoods.single.name, 'Protein oats');
  });

  test('signing out clears only the session flag', () async {
    final store = LocalStore();
    await store.saveSignedIn(true);
    await store.saveProfile(
      HealthProfile()
        ..name = 'Ada'
        ..age = 30
        ..height = 170
        ..weight = 65
        ..activity = 1.2,
    );
    await store.saveLog(<MealEntry>[
      MealEntry(
        food: const Food('Banana', 89, 1.1, 22.8, .3, ['banana']),
        grams: 100,
        category: 'Snack',
      ),
    ]);

    await store.saveSignedIn(false);
    final data = await LocalStore().load();
    expect(data.signedIn, isFalse);
    expect(data.profile.name, 'Ada');
    expect(data.entries, hasLength(1));
  });

  test('clearing log leaves profile intact', () async {
    final store = LocalStore();
    await store.saveProfile(HealthProfile()..name = 'Ada');
    await store.saveLog(<MealEntry>[
      MealEntry(
        food: const Food('Banana', 89, 1.1, 22.8, .3, ['banana']),
        grams: 100,
        category: 'Snack',
      ),
    ]);
    await store.clearLog();
    final data = await LocalStore().load();
    expect(data.profile.name, 'Ada');
    expect(data.entries, isEmpty);
  });

  test('ignores corrupt local JSON without crashing', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.demoSessionKey: true,
      LocalStore.profileKey: '{bad json',
      LocalStore.logKey: 'not a list',
      LocalStore.customFoodsKey: 'oops',
    });
    final data = await LocalStore().load();
    expect(data.signedIn, isTrue);
    expect(data.profile.isComplete, isFalse);
    expect(data.entries, isEmpty);
    expect(data.customFoods, isEmpty);
  });
}
