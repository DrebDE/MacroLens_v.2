import 'portion_unit.dart';

/// Where a food's per-100-gram nutrition values came from.
enum FoodSource { catalog, aiEstimate, custom }

/// A food with nutrition values expressed per 100 edible grams.
class Food {
  const Food(
    this.name,
    this.kcal100,
    this.protein100,
    this.carbs100,
    this.fat100,
    this.aliases, {
    this.id = '',
    this.category = '',
    this.servingGrams,
    this.servingLabel = '',
    this.source = FoodSource.catalog,
  });

  final String id;
  final String name;
  final String category;
  final double kcal100;
  final double protein100;
  final double carbs100;
  final double fat100;
  final List<String> aliases;
  final double? servingGrams;
  final String servingLabel;
  final FoodSource source;

  bool get isAiEstimate => source == FoodSource.aiEstimate;
  bool get isCustom => source == FoodSource.custom;

  String get servingDescription {
    if (servingGrams == null || servingGrams! <= 0) return '';
    final g = servingGrams!.round();
    return servingLabel.isEmpty ? '$g g' : '$servingLabel ($g g)';
  }

  double kcalFor(double grams) => kcal100 * grams / 100;
  double proteinFor(double grams) => protein100 * grams / 100;
  double carbsFor(double grams) => carbs100 * grams / 100;
  double fatFor(double grams) => fat100 * grams / 100;

  /// True when a per-100-gram nutrition set is finite and physically plausible.
  static bool plausiblePer100({
    required double kcal,
    required double protein,
    required double carbs,
    required double fat,
  }) {
    final values = [kcal, protein, carbs, fat];
    if (values.any((value) => !value.isFinite || value < 0)) return false;
    return kcal <= 900 &&
        protein <= 100 &&
        carbs <= 100 &&
        fat <= 100 &&
        protein + carbs + fat <= 105;
  }

  static bool validName(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed.length <= 120 &&
        !RegExp('[\\x00-\\x1F\\x7F]').hasMatch(trimmed);
  }

  /// Converts everyday "nutrition per serving" input into per-100-g values.
  ///
  /// Example: 8 g protein per 40 g serving becomes 20 g/100 g, so a 60 g
  /// portion evaluates to 12 g protein.
  static Food? fromServing({
    required String name,
    required double servingGrams,
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
  }) {
    if (!validName(name) ||
        !servingGrams.isFinite ||
        servingGrams < 1 ||
        servingGrams > maxPortionGrams) {
      return null;
    }
    final values = <double>[calories, protein, carbs, fat];
    if (values.any((value) => !value.isFinite || value < 0)) return null;
    final factor = 100 / servingGrams;
    final kcal100 = calories * factor;
    final protein100 = protein * factor;
    final carbs100 = carbs * factor;
    final fat100 = fat * factor;
    if (!plausiblePer100(
      kcal: kcal100,
      protein: protein100,
      carbs: carbs100,
      fat: fat100,
    )) {
      return null;
    }
    final trimmed = name.trim();
    return Food(
      trimmed,
      kcal100,
      protein100,
      carbs100,
      fat100,
      <String>[trimmed],
      id: 'custom_${trimmed.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_')}_${servingGrams.round()}',
      category: 'Custom',
      servingGrams: servingGrams,
      servingLabel: '1 serving',
      source: FoodSource.custom,
    );
  }

  Map<String, Object?> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'name': name,
        if (category.isNotEmpty) 'category': category,
        'kcal100': kcal100,
        'protein100': protein100,
        'carbs100': carbs100,
        'fat100': fat100,
        'aliases': aliases,
        if (servingGrams != null) 'servingGrams': servingGrams,
        if (servingLabel.isNotEmpty) 'servingLabel': servingLabel,
        'source': source.name,
      };

  static Food? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawName = raw['name'];
    final kcal = (raw['kcal100'] as num?)?.toDouble();
    final protein = (raw['protein100'] as num?)?.toDouble();
    final carbs = (raw['carbs100'] as num?)?.toDouble();
    final fat = (raw['fat100'] as num?)?.toDouble();
    if (rawName is! String || !validName(rawName)) return null;
    if (kcal == null ||
        protein == null ||
        carbs == null ||
        fat == null ||
        !plausiblePer100(
          kcal: kcal,
          protein: protein,
          carbs: carbs,
          fat: fat,
        )) {
      return null;
    }
    final rawAliases = raw['aliases'];
    final aliases = rawAliases is List
        ? rawAliases
            .whereType<String>()
            .where((a) => a.trim().isNotEmpty)
            .toList()
        : <String>[];
    final rawSource = raw['source'];
    final source = FoodSource.values.firstWhere(
      (candidate) => candidate.name == rawSource,
      orElse: () => FoodSource.catalog,
    );
    final rawServing = (raw['servingGrams'] as num?)?.toDouble();
    return Food(
      rawName.trim(),
      kcal,
      protein,
      carbs,
      fat,
      aliases,
      id: raw['id'] is String ? (raw['id'] as String).trim() : '',
      category:
          raw['category'] is String ? (raw['category'] as String).trim() : '',
      servingGrams: rawServing != null &&
              rawServing.isFinite &&
              rawServing > 0 &&
              rawServing <= maxPortionGrams
          ? rawServing
          : null,
      servingLabel: raw['servingLabel'] is String
          ? (raw['servingLabel'] as String).trim()
          : '',
      source: source,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Food) return false;
    if (id.isNotEmpty && other.id.isNotEmpty) {
      return id == other.id && source == other.source;
    }
    return name == other.name &&
        source == other.source &&
        (kcal100 - other.kcal100).abs() < 0.01 &&
        (protein100 - other.protein100).abs() < 0.01 &&
        (carbs100 - other.carbs100).abs() < 0.01 &&
        (fat100 - other.fat100).abs() < 0.01;
  }

  @override
  int get hashCode => id.isNotEmpty
      ? Object.hash(id, source)
      : Object.hash(
          name,
          source,
          kcal100.round(),
          protein100.round(),
          carbs100.round(),
          fat100.round(),
        );
}
