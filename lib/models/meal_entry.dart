import 'food.dart';
import 'portion_unit.dart';

const mealCategories = <String>['Breakfast', 'Lunch', 'Dinner', 'Snack'];

int _entryIdCounter = 0;

String generateEntryId() {
  _entryIdCounter++;
  final now = DateTime.now().microsecondsSinceEpoch;
  return 'e_${now}_$_entryIdCounter';
}

/// Normalizes a stored or supplied meal category into one of [mealCategories].
String normalizeMealCategory(Object? raw) {
  if (raw is! String) return 'Snack';
  final trimmed = raw.trim();
  if (trimmed == 'Snacks') return 'Snack';
  if (mealCategories.contains(trimmed)) return trimmed;
  return 'Snack';
}

/// Best-guess meal for a new entry based on the current time.
String defaultMealForNow({DateTime? now}) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 11) return 'Breakfast';
  if (hour < 16) return 'Lunch';
  if (hour < 21) return 'Dinner';
  return 'Snack';
}

/// One logged food portion.
class MealEntry {
  MealEntry({
    String? id,
    required this.food,
    required this.grams,
    required String category,
    DateTime? date,
  })  : id = (id == null || id.trim().isEmpty) ? generateEntryId() : id.trim(),
        category = normalizeMealCategory(category),
        date = date ?? DateTime.now();

  final String id;
  final Food food;
  final double grams;
  final String category;
  final DateTime date;

  double get kcal => food.kcalFor(grams);
  double get protein => food.proteinFor(grams);
  double get carbs => food.carbsFor(grams);
  double get fat => food.fatFor(grams);

  MealEntry copyWith({
    Food? food,
    double? grams,
    String? category,
    DateTime? date,
  }) =>
      MealEntry(
        id: id,
        food: food ?? this.food,
        grams: grams ?? this.grams,
        category: category ?? this.category,
        date: date ?? this.date,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'food': food.toJson(),
        'grams': grams,
        'category': category,
        'date': date.toIso8601String(),
      };

  static MealEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final food = Food.fromJson(raw['food']);
    final grams = (raw['grams'] as num?)?.toDouble();
    final rawDate = raw['date'];
    final date = rawDate is String ? DateTime.tryParse(rawDate) : null;
    if (food == null ||
        grams == null ||
        !grams.isFinite ||
        grams <= 0 ||
        grams > maxPortionGrams ||
        date == null) {
      return null;
    }
    final rawId = raw['id'] is String ? (raw['id'] as String).trim() : null;
    return MealEntry(
      id: rawId,
      food: food,
      grams: grams,
      category: normalizeMealCategory(raw['category']),
      date: date,
    );
  }
}
