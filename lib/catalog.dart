import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

/// Core synchronous fallback catalog used before the bundled JSON database is
/// loaded (or in lightweight unit tests). Values are typical per-100-g edible
/// composition values (USDA FoodData Central / standard home recipes).
const coreCatalog = <Food>[
  Food(
    'White rice, cooked',
    130,
    2.7,
    28.2,
    0.3,
    ['cooked white rice', 'white rice', 'rice', 'steamed rice', 'kanin'],
    id: 'white_rice',
    category: 'Grains & breads',
    servingGrams: 158,
    servingLabel: '1 cup',
  ),
  Food(
    'Chicken breast, grilled',
    165,
    31.0,
    0.0,
    3.6,
    ['grilled chicken breast', 'chicken breast', 'grilled chicken'],
    id: 'chicken_breast',
    category: 'Meat & poultry',
    servingGrams: 120,
    servingLabel: '1 small breast',
  ),
  Food(
    'Egg, boiled',
    155,
    12.6,
    1.1,
    10.6,
    ['cooked egg', 'boiled egg', 'hard boiled egg', 'egg', 'eggs'],
    id: 'egg_boiled',
    category: 'Eggs & dairy',
    servingGrams: 50,
    servingLabel: '1 large egg',
  ),
  Food(
    'Banana',
    89,
    1.1,
    22.8,
    0.3,
    ['banana', 'bananas', 'saging'],
    id: 'banana',
    category: 'Fruits',
    servingGrams: 118,
    servingLabel: '1 medium',
  ),
  Food(
    'Salmon, cooked',
    206,
    22.0,
    0.0,
    12.4,
    ['cooked salmon', 'grilled salmon', 'baked salmon', 'salmon fillet', 'salmon'],
    id: 'salmon',
    category: 'Fish & seafood',
    servingGrams: 125,
    servingLabel: '1 fillet',
  ),
  Food(
    'Oatmeal, cooked',
    71,
    2.5,
    12.0,
    1.5,
    ['cooked oatmeal', 'oatmeal', 'porridge', 'oats'],
    id: 'oatmeal',
    category: 'Grains & breads',
    servingGrams: 234,
    servingLabel: '1 cup',
  ),
  Food(
    'Baked potato',
    93,
    2.5,
    21.0,
    0.1,
    ['baked potato', 'jacket potato', 'potato'],
    id: 'baked_potato',
    category: 'Grains & breads',
    servingGrams: 173,
    servingLabel: '1 medium',
  ),
  Food(
    'Broccoli, cooked',
    35,
    2.4,
    7.2,
    0.4,
    ['cooked broccoli', 'broccoli', 'steamed broccoli'],
    id: 'broccoli',
    category: 'Vegetables',
    servingGrams: 156,
    servingLabel: '1 cup',
  ),
  Food(
    'Whole-wheat bread',
    252,
    12.4,
    43.0,
    3.5,
    ['whole wheat bread', 'wheat bread', 'brown bread', 'wholemeal bread'],
    id: 'wheat_bread',
    category: 'Grains & breads',
    servingGrams: 32,
    servingLabel: '1 slice',
  ),
  Food(
    'Avocado',
    160,
    2.0,
    8.5,
    14.7,
    ['avocado', 'avocados', 'avocado slices', 'abukado'],
    id: 'avocado',
    category: 'Fruits',
    servingGrams: 68,
    servingLabel: '1/2 fruit',
  ),
  Food(
    'Greek yogurt, plain',
    59,
    10.3,
    3.6,
    0.4,
    ['greek yogurt', 'plain greek yogurt', 'greek yoghurt'],
    id: 'greek_yogurt',
    category: 'Eggs & dairy',
    servingGrams: 170,
    servingLabel: '1 container',
  ),
  Food(
    'Tomato',
    18,
    0.9,
    3.9,
    0.2,
    ['tomato', 'tomatoes', 'kamatis'],
    id: 'tomato',
    category: 'Vegetables',
    servingGrams: 123,
    servingLabel: '1 medium',
  ),
  Food(
    'Lettuce',
    15,
    1.4,
    2.9,
    0.2,
    ['lettuce', 'romaine', 'iceberg', 'salad greens'],
    id: 'lettuce',
    category: 'Vegetables',
    servingGrams: 47,
    servingLabel: '1 cup shredded',
  ),
  Food(
    'Pork adobo',
    269,
    17.0,
    3.0,
    21.0,
    ['pork adobo', 'adobong baboy', 'adobo pork'],
    id: 'pork_adobo',
    category: 'Filipino dishes',
    servingGrams: 180,
    servingLabel: '1 serving',
  ),
  Food(
    'Apple',
    52,
    0.3,
    13.8,
    0.2,
    ['apple', 'apples', 'red apple', 'green apple', 'mansanas'],
    id: 'apple',
    category: 'Fruits',
    servingGrams: 182,
    servingLabel: '1 medium',
  ),
  Food(
    'Milk, low-fat (2%)',
    50,
    3.3,
    4.8,
    2.0,
    ['milk 2%', 'low fat milk', '2% milk'],
    id: 'milk_low_fat',
    category: 'Eggs & dairy',
    servingGrams: 244,
    servingLabel: '1 cup',
  ),
  Food(
    'Cheddar cheese',
    403,
    24.9,
    1.3,
    33.1,
    ['cheddar', 'cheddar cheese', 'cheese slice'],
    id: 'cheddar',
    category: 'Eggs & dairy',
    servingGrams: 28,
    servingLabel: '1 slice',
  ),
  Food(
    'Pasta, cooked',
    158,
    5.8,
    30.9,
    0.9,
    ['cooked pasta', 'pasta', 'macaroni', 'penne'],
    id: 'pasta',
    category: 'Grains & breads',
    servingGrams: 140,
    servingLabel: '1 cup',
  ),
  Food(
    'Tofu, firm',
    144,
    15.8,
    2.8,
    8.7,
    ['firm tofu', 'tofu', 'tokwa', 'bean curd'],
    id: 'tofu',
    category: 'Plant protein',
    servingGrams: 126,
    servingLabel: '1/2 cup',
  ),
  Food(
    'Black beans, cooked',
    132,
    8.9,
    23.7,
    0.5,
    ['cooked black beans', 'black beans'],
    id: 'black_beans',
    category: 'Plant protein',
    servingGrams: 172,
    servingLabel: '1 cup',
  ),
  Food(
    'Almonds',
    579,
    21.2,
    21.6,
    49.9,
    ['almond', 'almonds'],
    id: 'almonds',
    category: 'Snacks & sweets',
    servingGrams: 28,
    servingLabel: '1 handful',
  ),
  Food(
    'Olive oil',
    884,
    0.0,
    0.0,
    100.0,
    ['olive oil'],
    id: 'olive_oil',
    category: 'Fats & condiments',
    servingGrams: 14,
    servingLabel: '1 tbsp',
  ),
  Food(
    'Orange',
    47,
    0.9,
    11.8,
    0.1,
    ['orange', 'oranges', 'dalandan'],
    id: 'orange',
    category: 'Fruits',
    servingGrams: 131,
    servingLabel: '1 medium',
  ),
  Food(
    'Carrots',
    41,
    0.9,
    9.6,
    0.2,
    ['carrot', 'carrots', 'karot'],
    id: 'carrots',
    category: 'Vegetables',
    servingGrams: 61,
    servingLabel: '1 medium',
  ),
  Food(
    'Sweet potato, baked',
    90,
    2.0,
    20.7,
    0.2,
    ['baked sweet potato', 'sweet potato', 'sweet potatoes', 'kamote'],
    id: 'sweet_potato',
    category: 'Grains & breads',
    servingGrams: 114,
    servingLabel: '1 medium',
  ),
  Food(
    'Shrimp, cooked',
    99,
    24.0,
    0.2,
    0.3,
    ['cooked shrimp', 'shrimp', 'prawns', 'hipon'],
    id: 'shrimp',
    category: 'Fish & seafood',
    servingGrams: 85,
    servingLabel: '3 oz',
  ),
  Food(
    'Beef steak, grilled',
    206,
    30.5,
    0.0,
    9.4,
    ['cooked beef steak', 'beef steak', 'grilled steak', 'steak'],
    id: 'beef_steak',
    category: 'Meat & poultry',
    servingGrams: 150,
    servingLabel: '1 steak',
  ),
  Food(
    'Coffee, black',
    1,
    0.1,
    0.0,
    0.0,
    ['black coffee', 'brewed coffee', 'americano', 'kape'],
    id: 'coffee_black',
    category: 'Drinks',
    servingGrams: 240,
    servingLabel: '1 cup',
  ),
  Food(
    'Fried chicken, breaded',
    258,
    23.0,
    9.0,
    14.5,
    ['fried chicken', 'crispy chicken', 'chickenjoy'],
    id: 'fried_chicken',
    category: 'Meat & poultry',
    servingGrams: 140,
    servingLabel: '1 piece',
  ),
];

/// Searchable on-device food library loaded from `assets/food_database.json`.
class FoodCatalog {
  FoodCatalog(List<Food> foods) : foods = List.unmodifiable(foods);

  static const assetPath = 'assets/food_database.json';

  final List<Food> foods;

  /// Active catalog used by helpers across the app; upgraded to the full
  /// 240+ food database as soon as [loadDefault] runs at startup.
  static FoodCatalog active = FoodCatalog(coreCatalog);
  static bool _assetLoaded = false;

  static Future<FoodCatalog> loadDefault() async {
    if (_assetLoaded) return active;
    try {
      final raw = await rootBundle.loadString(assetPath);
      final loaded = FoodCatalog.fromJsonString(raw);
      if (loaded.foods.isNotEmpty) {
        active = loaded;
        _assetLoaded = true;
        return loaded;
      }
    } catch (_) {
      // Keep the synchronous core catalog if the asset bundle is unavailable.
    }
    return active;
  }

  factory FoodCatalog.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return FoodCatalog(coreCatalog);
    final rows = decoded['foods'];
    if (rows is! List) return FoodCatalog(coreCatalog);
    final foods = <Food>[];
    for (final row in rows) {
      if (row is! List || row.length < 10) continue;
      final id = row[0];
      final name = row[1];
      final category = row[2];
      final kcal = (row[3] as num?)?.toDouble();
      final protein = (row[4] as num?)?.toDouble();
      final carbs = (row[5] as num?)?.toDouble();
      final fat = (row[6] as num?)?.toDouble();
      if (id is! String ||
          name is! String ||
          category is! String ||
          kcal == null ||
          protein == null ||
          carbs == null ||
          fat == null) {
        continue;
      }
      if (!Food.validName(name) ||
          !Food.plausiblePer100(
            kcal: kcal,
            protein: protein,
            carbs: carbs,
            fat: fat,
          )) {
        continue;
      }
      final servingGrams = (row[7] as num?)?.toDouble();
      final servingLabel = row[8] is String ? (row[8] as String).trim() : '';
      final aliases = row[9] is String
          ? (row[9] as String)
              .split('|')
              .map((a) => a.trim())
              .where((a) => a.isNotEmpty)
              .toList()
          : <String>[];
      foods.add(
        Food(
          name.trim(),
          kcal,
          protein,
          carbs,
          fat,
          aliases,
          id: id.trim(),
          category: category.trim(),
          servingGrams:
              servingGrams != null && servingGrams > 0 ? servingGrams : null,
          servingLabel: servingLabel,
          source: FoodSource.catalog,
        ),
      );
    }
    return FoodCatalog(foods);
  }

  /// High-precision matching for scanner labels.
  ///
  /// Prefers a genuine catalog match and returns null rather than silently
  /// substituting an unrelated food (for example "chicken tikka masala" will
  /// not fall back to plain chicken breast, and "cheeseburger" will not match
  /// cheddar cheese).
  Food? matchFood(String text, {List<Food> customFoods = const []}) {
    final normalizedQuery = normalizeFoodText(text);
    if (normalizedQuery.isEmpty) return null;
    final queryTokens = _matchTokens(normalizedQuery);
    if (queryTokens.isEmpty) return null;

    Food? best;
    var bestScore = 0.0;
    final pool = <Food>[...customFoods, ...foods];

    for (final food in pool) {
      final candidateNames = <String>[food.name, ...food.aliases];
      for (final rawName in candidateNames) {
        final normalizedCandidate = normalizeFoodText(rawName);
        if (normalizedCandidate.isEmpty) continue;

        double score = 0;
        if (normalizedCandidate == normalizedQuery) {
          score = 1000;
        } else {
          final candidateTokens = _matchTokens(normalizedCandidate);
          if (candidateTokens.isEmpty) continue;
          if (queryTokens.length == candidateTokens.length &&
              queryTokens.containsAll(candidateTokens)) {
            score = 950;
          } else {
            final common = queryTokens.intersection(candidateTokens).length;
            if (common == 0) continue;
            final precision = common / queryTokens.length;
            final recall = common / candidateTokens.length;
            final f1 = 2 * precision * recall / (precision + recall);
            if (precision >= 0.65 && recall >= 0.65 && f1 >= 0.72) {
              score = 500 + f1 * 400 + common * 10;
            }
          }
        }

        if (score > bestScore) {
          bestScore = score;
          best = food;
        }
      }
    }
    return best;
  }

  /// Interactive text search for the food picker across custom & catalog foods.
  List<Food> search(
    String query, {
    List<Food> customFoods = const [],
    int limit = 80,
  }) {
    final pool = <Food>[...customFoods, ...foods];
    final q = normalizeFoodText(query);
    if (q.isEmpty) return pool.take(limit).toList();
    final qTokens = _searchTokens(q);
    final scored = <(Food, double)>[];

    for (final food in pool) {
      final s = _searchScore(q, qTokens, food);
      if (s > 0) scored.add((food, s));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

  static double _searchScore(String q, Set<String> qTokens, Food food) {
    var best = 0.0;
    final names = <String>[food.name, ...food.aliases];
    for (var i = 0; i < names.length; i++) {
      final n = normalizeFoodText(names[i]);
      if (n.isEmpty) continue;
      final nameBonus = i == 0 ? 5.0 : 0.0;
      if (n == q) return 120 + nameBonus;
      if (n.startsWith(q)) {
        final s = 95 + nameBonus;
        if (s > best) best = s;
      } else if (n.contains(q)) {
        final s = 72 + nameBonus;
        if (s > best) best = s;
      }
      if (qTokens.isNotEmpty) {
        final nTokens = _searchTokens(n);
        if (nTokens.containsAll(qTokens)) {
          final s = 85 + nameBonus;
          if (s > best) best = s;
        } else {
          final common = qTokens.intersection(nTokens).length;
          if (common > 0) {
            final s = 30 + (common / qTokens.length) * 40 + nameBonus;
            if (s > best) best = s;
          }
        }
      }
    }
    if (best == 0 && food.category.isNotEmpty) {
      final cat = normalizeFoodText(food.category);
      if (cat.contains(q)) best = 20;
    }
    return best;
  }
}

/// Top-level convenience helpers backed by [FoodCatalog.active].
List<Food> get catalog => FoodCatalog.active.foods;

Food? matchFood(String text, {List<Food> customFoods = const []}) =>
    FoodCatalog.active.matchFood(text, customFoods: customFoods);

List<Food> searchCatalog(String query, {List<Food> customFoods = const []}) =>
    FoodCatalog.active.search(query, customFoods: customFoods);

String normalizeFoodText(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9\\s]'), ' ')
    .replaceAll(RegExp('\\s+'), ' ')
    .trim();

const _fillerWords = <String>{
  'a',
  'an',
  'the',
  'of',
  'with',
  'and',
  'in',
  'on',
  'plate',
  'bowl',
  'serving',
  'some',
  'piece',
  'slice',
  'cup',
  'glass',
  'fresh',
  'homemade',
  'cooked',
  'plain',
  'style',
};

String _stem(String token) {
  if (token.endsWith('ies') && token.length > 4) {
    return '${token.substring(0, token.length - 3)}y';
  }
  if (token.endsWith('oes') && token.length > 4) {
    return token.substring(0, token.length - 2);
  }
  if (token.length > 3 &&
      token.endsWith('s') &&
      !token.endsWith('ss') &&
      !token.endsWith('us')) {
    return token.substring(0, token.length - 1);
  }
  return token;
}

Set<String> _matchTokens(String normalized) => normalized
    .split(' ')
    .where((token) => token.isNotEmpty)
    .map(_stem)
    .where((token) => !_fillerWords.contains(token))
    .toSet();

Set<String> _searchTokens(String normalized) => normalized
    .split(' ')
    .where((token) => token.isNotEmpty)
    .map(_stem)
    .toSet();
