import 'package:flutter_test/flutter_test.dart';
import 'package:macrolens/models/food.dart';
import 'package:macrolens/models/health_profile.dart';
import 'package:macrolens/models/meal_entry.dart';
import 'package:macrolens/models/portion_unit.dart';

void main() {
  group('MealEntry nutrition scaling', () {
    const food = Food('Test food', 200, 10, 20, 5, ['test']);

    test('scales per-100-gram values by grams / 100', () {
      final entry = MealEntry(food: food, grams: 250, category: 'Lunch');
      expect(entry.kcal, 500);
      expect(entry.protein, 25);
      expect(entry.carbs, 50);
      expect(entry.fat, 12.5);
    });

    test('normalizes legacy Snacks category to Snack', () {
      final entry = MealEntry(food: food, grams: 30, category: 'Snacks');
      expect(entry.category, 'Snack');
      expect(entry.kcal, 60);
      expect(entry.protein, 3);
      expect(entry.carbs, 6);
      expect(entry.fat, 1.5);
    });

    test('copyWith preserves unique entry id for exact editing and undo', () {
      final original = MealEntry(food: food, grams: 100, category: 'Lunch');
      final edited = original.copyWith(grams: 180, category: 'Dinner');
      expect(edited.id, original.id);
      expect(edited.grams, 180);
      expect(edited.category, 'Dinner');
    });
  });

  group('Portion units', () {
    test('ounces convert to grams and back', () {
      expect(PortionUnit.ounces.toGrams(4), closeTo(113.398, 0.001));
      expect(PortionUnit.ounces.fromGrams(113.398), closeTo(4, 0.0001));
      expect(PortionUnit.grams.toGrams(150), 150);
    });

    test('formats grams and ounces for display', () {
      expect(PortionUnit.grams.formatGrams(150), '150');
      expect(PortionUnit.grams.formatGrams(2.5), '2.5');
      expect(PortionUnit.ounces.formatGrams(113.398), '4');
      expect(PortionUnit.ounces.formatGrams(150), '5.3');
    });
  });

  group('HealthProfile targets', () {
    HealthProfile adult() => HealthProfile()
      ..name = 'Ada'
      ..age = 30
      ..height = 180
      ..weight = 80
      ..activity = 1.55
      ..goal = 'Maintain weight'
      ..formulaSetting = 'Male';

    test('uses Mifflin-St Jeor and activity factor for adults', () {
      final profile = adult();
      expect(profile.isComplete, isTrue);
      expect(profile.canEstimateCalories, isTrue);
      expect(profile.bmr, 1780);
      expect(profile.maintenanceCalories, closeTo(2759, 0.001));
      expect(profile.calories, 2759);
    });

    test('applies modest goal adjustment', () {
      final profile = adult();
      profile.goal = 'Lose weight';
      expect(profile.goalAdjustment, -250);
      expect(profile.calories, 2509);
      profile.goal = 'Gain weight';
      expect(profile.goalAdjustment, 200);
      expect(profile.calories, 2959);
    });

    test('uses 30/40/30 macro split', () {
      final profile = adult();
      expect(profile.proteinGoal, closeTo(2759 * .30 / 4, 0.001));
      expect(profile.carbsGoal, closeTo(2759 * .40 / 4, 0.001));
      expect(profile.fatGoal, closeTo(2759 * .30 / 9, 0.001));
      final macroCalories =
          profile.proteinGoal * 4 + profile.carbsGoal * 4 + profile.fatGoal * 9;
      expect(macroCalories, closeTo(profile.calories, 0.001));
    });

    test('hides calculated targets for users under 18', () {
      final profile = adult()..age = 17;
      expect(profile.isComplete, isTrue);
      expect(profile.canEstimateCalories, isFalse);
      expect(profile.calories, 0);
      expect(profile.proteinGoal, 0);
      expect(profile.carbsGoal, 0);
      expect(profile.fatGoal, 0);
    });

    test('requires complete in-range profile fields', () {
      final profile = HealthProfile();
      expect(profile.isComplete, isFalse);
      profile
        ..name = 'Ada'
        ..age = 30
        ..height = 180
        ..weight = 80
        ..activity = 1.55;
      expect(profile.isComplete, isTrue);
      profile.age = 12;
      expect(profile.isComplete, isFalse);
      profile
        ..age = 30
        ..height = 90;
      expect(profile.isComplete, isFalse);
      profile.height = 180;
      profile.weight = 400;
      expect(profile.isComplete, isFalse);
    });

    test('round-trips through JSON including weight check-in history', () {
      final profile = adult()
        ..goalWeight = 75
        ..recordWeight(82.0, at: DateTime(2026, 9, 1))
        ..recordWeight(80.0, at: DateTime(2026, 10, 5));
      final restored = HealthProfile()
        ..restore(profile.toJson().cast<String, dynamic>());
      expect(restored.name, 'Ada');
      expect(restored.age, 30);
      expect(restored.height, 180);
      expect(restored.weight, 80);
      expect(restored.activity, 1.55);
      expect(restored.goal, 'Maintain weight');
      expect(restored.goalWeight, 75);
      expect(restored.formulaSetting, 'Male');
      expect(restored.calories, profile.calories);
      expect(restored.weightHistory, hasLength(2));
      expect(restored.weightHistory.first.kg, 82.0);
      expect(restored.weightHistory.last.kg, 80.0);
      expect(
        restored.weightCheckInDue(now: DateTime(2026, 11, 20)),
        isTrue,
      );
      expect(
        restored.weightCheckInDue(now: DateTime(2026, 10, 20)),
        isFalse,
      );
    });

    test('recordWeight merges same-day check-ins and recalculates targets', () {
      final profile = adult();
      final beforeKcal = profile.calories;
      final day = DateTime(2026, 11, 21);
      profile.recordWeight(78.0, at: day);
      profile.recordWeight(75.0, at: day);
      expect(profile.weight, 75.0);
      expect(profile.weightHistory, hasLength(1));
      expect(profile.calories, lessThan(beforeKcal));
    });
  });

  group('Custom food serving normalization', () {
    test('8 g protein per 40 g serving evaluates to 12 g for 60 g eaten', () {
      final food = Food.fromServing(
        name: 'Oat crunch bar',
        servingGrams: 40,
        calories: 180,
        protein: 8,
        carbs: 20,
        fat: 6,
      );
      expect(food, isNotNull);
      expect(food!.source, FoodSource.custom);
      expect(food.protein100, closeTo(20, 0.001));
      expect(food.proteinFor(60), closeTo(12, 0.001));
      expect(food.kcalFor(60), closeTo(270, 0.001));
      expect(food.carbsFor(60), closeTo(30, 0.001));
      expect(food.fatFor(60), closeTo(9, 0.001));
    });

    test('rejects invalid custom serving data', () {
      expect(
        Food.fromServing(
          name: 'Bad serving',
          servingGrams: 0,
          calories: 100,
          protein: 10,
          carbs: 10,
          fat: 2,
        ),
        isNull,
      );
      expect(
        Food.fromServing(
          name: 'Impossible density',
          servingGrams: 1,
          calories: 5000,
          protein: 10,
          carbs: 10,
          fat: 2,
        ),
        isNull,
      );
      expect(
        Food.fromServing(
          name: '',
          servingGrams: 100,
          calories: 100,
          protein: 10,
          carbs: 10,
          fat: 2,
        ),
        isNull,
      );
    });
  });

  test('default meal follows time of day', () {
    expect(defaultMealForNow(now: DateTime(2026, 1, 1, 8)), 'Breakfast');
    expect(defaultMealForNow(now: DateTime(2026, 1, 1, 13)), 'Lunch');
    expect(defaultMealForNow(now: DateTime(2026, 1, 1, 19)), 'Dinner');
    expect(defaultMealForNow(now: DateTime(2026, 1, 1, 23)), 'Snack');
  });
}
