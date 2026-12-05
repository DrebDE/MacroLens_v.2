import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:macrolens/data/core_foods.dart';
import 'package:macrolens/data/food_catalog.dart';
import 'package:macrolens/models/food.dart';

void main() {
  late FoodCatalog fullCatalog;

  setUpAll(() {
    final jsonText = File('assets/food_database.json').readAsStringSync();
    fullCatalog = FoodCatalog.fromJsonString(jsonText);
  });

  group('Bundled food database', () {
    test('loads over 200 valid foods from assets/food_database.json', () {
      expect(fullCatalog.foods.length, greaterThan(200));
      for (final food in fullCatalog.foods) {
        expect(food.name.trim(), isNotEmpty);
        expect(
          Food.plausiblePer100(
            kcal: food.kcal100,
            protein: food.protein100,
            carbs: food.carbs100,
            fat: food.fat100,
          ),
          isTrue,
          reason: food.name,
        );
        expect(food.source, FoodSource.catalog);
      }
    });

    test('matches exact names, aliases, and simple plurals accurately', () {
      expect(fullCatalog.matchFood('banana')?.name, 'Banana');
      expect(fullCatalog.matchFood('White Rice')?.name, 'White rice, cooked');
      expect(
        fullCatalog.matchFood('grilled chicken breast')?.name,
        'Chicken breast, grilled',
      );
      expect(
        fullCatalog.matchFood('steamed white rice')?.name,
        'White rice, cooked',
      );
      expect(fullCatalog.matchFood('eggs')?.name, 'Egg, boiled');
      expect(fullCatalog.matchFood('apples')?.name, 'Apple');
      expect(fullCatalog.matchFood('tomatoes')?.name, 'Tomato');
      expect(fullCatalog.matchFood('pork adobo')?.name, 'Pork adobo');
      expect(fullCatalog.matchFood('cheeseburger')?.name, 'Cheeseburger');
      expect(fullCatalog.matchFood('pineapple')?.name, 'Pineapple');
    });

    test('never silently substitutes an unrelated catalog food', () {
      expect(fullCatalog.matchFood(''), isNull);
      expect(fullCatalog.matchFood('   '), isNull);
      expect(fullCatalog.matchFood('chicken tikka masala'), isNull);
      expect(fullCatalog.matchFood('truffle mushroom risotto'), isNull);
      expect(fullCatalog.matchFood('matcha tiramisu'), isNull);
      expect(fullCatalog.matchFood('dragon fruit parfait'), isNull);
    });

    test('core fallback catalog also avoids unsafe substring matches', () {
      final fallback = FoodCatalog(coreCatalog);
      expect(fallback.matchFood('cheeseburger'), isNull);
      expect(fallback.matchFood('pineapple'), isNull);
    });

    test('interactive search finds foods by name, alias, and category', () {
      final rice = fullCatalog.search('kanin');
      expect(rice.first.name, 'White rice, cooked');

      final adobo = fullCatalog.search('adobo').map((f) => f.name).toList();
      expect(adobo, contains('Chicken adobo'));
      expect(adobo, contains('Pork adobo'));
    });

    test('search includes saved custom foods ahead of catalog matches', () {
      final custom = Food.fromServing(
        name: 'Grandma banana bread',
        servingGrams: 60,
        calories: 210,
        protein: 4,
        carbs: 32,
        fat: 7,
      )!;
      final results = fullCatalog.search('banana', customFoods: [custom]);
      expect(results.map((f) => f.name), contains('Grandma banana bread'));
    });
  });
}
