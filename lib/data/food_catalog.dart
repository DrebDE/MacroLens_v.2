import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/food.dart';
import 'core_foods.dart';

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
  /// substituting an unrelated food.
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
