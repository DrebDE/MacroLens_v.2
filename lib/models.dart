import 'dart:math' as math;

/// Where a food's per-100-gram nutrition values came from.
enum FoodSource { catalog, aiEstimate, custom }

const mealCategories = <String>['Breakfast', 'Lunch', 'Dinner', 'Snack'];

const double gramsPerOunce = 28.349523125;
const double maxPortionGrams = 5000;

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

/// One on-device weight check-in entry for tracking monthly progress.
class WeightCheckIn {
  const WeightCheckIn({required this.date, required this.kg});

  final DateTime date;
  final double kg;

  Map<String, Object?> toJson() => {
        'date': date.toIso8601String(),
        'kg': kg,
      };

  static WeightCheckIn? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawDate = raw['date'];
    final date = rawDate is String ? DateTime.tryParse(rawDate) : null;
    final kg = (raw['kg'] as num?)?.toDouble();
    if (date == null || kg == null || !kg.isFinite || kg < 30 || kg > 350) {
      return null;
    }
    return WeightCheckIn(date: date, kg: kg);
  }
}

/// Profile data and the adult daily nutrition target calculation.
///
/// Calculated targets are hidden for users under 18.
class HealthProfile {
  String name = '';
  String formulaSetting = 'Average';
  String goal = 'Maintain weight';
  int age = 0;
  double height = 0;
  double weight = 0;
  double activity = 1.2;
  double? goalWeight;
  List<WeightCheckIn> weightHistory = <WeightCheckIn>[];

  static const _maxWeightHistory = 36;

  static const goals = <String>[
    'Lose weight',
    'Maintain weight',
    'Gain weight',
  ];
  static const formulaSettings = <String>['Female', 'Male', 'Average'];
  static const activityLevels = <double>[1.2, 1.375, 1.55, 1.725];

  static const proteinShare = 0.30;
  static const carbsShare = 0.40;
  static const fatShare = 0.30;

  bool get isComplete =>
      name.trim().isNotEmpty &&
      name.trim().length <= 60 &&
      age >= 13 &&
      age <= 110 &&
      height >= 100 &&
      height <= 250 &&
      weight >= 30 &&
      weight <= 350 &&
      goals.contains(goal) &&
      formulaSettings.contains(formulaSetting) &&
      activityLevels.contains(activity) &&
      (goalWeight == null || (goalWeight! >= 30 && goalWeight! <= 350));

  bool get isAdult => age >= 18;
  bool get canEstimateCalories => isComplete && isAdult;

  double get formulaConstant => switch (formulaSetting) {
        'Female' => -161,
        'Male' => 5,
        _ => -78,
      };

  double get bmr => 10 * weight + 6.25 * height - 5 * age + formulaConstant;

  double get maintenanceCalories => bmr * activity;

  double get goalAdjustment => switch (goal) {
        'Lose weight' => -250,
        'Gain weight' => 200,
        _ => 0,
      };

  double get calories => canEstimateCalories
      ? (maintenanceCalories + goalAdjustment).clamp(0, 10000).roundToDouble()
      : 0;

  double get proteinGoal => calories * proteinShare / 4;
  double get carbsGoal => calories * carbsShare / 4;
  double get fatGoal => calories * fatShare / 9;

  String get activityLabel => switch (activity) {
        1.2 => 'Mostly sitting',
        1.375 => 'Light activity',
        1.55 => 'Moderate activity',
        _ => 'Very active',
      };

  DateTime? get lastWeightCheckIn =>
      weightHistory.isEmpty ? null : weightHistory.last.date;

  /// True when a monthly weight check-in is recommended (30+ days since last).
  bool weightCheckInDue({DateTime? now}) {
    final last = lastWeightCheckIn;
    if (last == null) return false;
    final today = now ?? DateTime.now();
    return today.difference(last).inDays >= 30;
  }

  /// Records a weight measurement for [at] (merging same-day updates) and
  /// updates [weight] so daily calorie targets recalculate immediately.
  void recordWeight(double newKg, {DateTime? at}) {
    if (!newKg.isFinite || newKg < 30 || newKg > 350) return;
    weight = newKg;
    final when = at ?? DateTime.now();
    final day = DateTime(when.year, when.month, when.day);
    final updated = List<WeightCheckIn>.from(weightHistory);
    final existingIdx = updated.indexWhere(
      (item) =>
          item.date.year == day.year &&
          item.date.month == day.month &&
          item.date.day == day.day,
    );
    final checkIn = WeightCheckIn(date: day, kg: newKg);
    if (existingIdx >= 0) {
      updated[existingIdx] = checkIn;
    } else {
      updated.add(checkIn);
    }
    updated.sort((a, b) => a.date.compareTo(b.date));
    if (updated.length > _maxWeightHistory) {
      updated.removeRange(0, updated.length - _maxWeightHistory);
    }
    weightHistory = updated;
  }

  HealthProfile clone() => HealthProfile()
    ..name = name
    ..formulaSetting = formulaSetting
    ..goal = goal
    ..age = age
    ..height = height
    ..weight = weight
    ..activity = activity
    ..goalWeight = goalWeight
    ..weightHistory = List<WeightCheckIn>.from(weightHistory);

  void copyFrom(HealthProfile other) {
    name = other.name;
    formulaSetting = other.formulaSetting;
    goal = other.goal;
    age = other.age;
    height = other.height;
    weight = other.weight;
    activity = other.activity;
    goalWeight = other.goalWeight;
    weightHistory = List<WeightCheckIn>.from(other.weightHistory);
  }

  Map<String, Object?> toJson() => {
        'name': name.trim(),
        'age': age,
        'height': height,
        'weight': weight,
        'formulaSetting': formulaSetting,
        'activity': activity,
        'goal': goal,
        'goalWeight': goalWeight,
        'weightHistory': weightHistory.map((w) => w.toJson()).toList(),
      };

  void restore(Map<String, dynamic> data) {
    name = data['name'] is String ? (data['name'] as String).trim() : '';
    age = _readInt(data['age']) ?? 0;
    height = _readDouble(data['height']) ?? 0;
    weight = _readDouble(data['weight']) ?? 0;

    final savedFormula = data['formulaSetting'];
    formulaSetting = formulaSettings.contains(savedFormula)
        ? savedFormula as String
        : 'Average';

    final savedActivity = _readDouble(data['activity']);
    activity = savedActivity != null && activityLevels.contains(savedActivity)
        ? savedActivity
        : 1.2;

    final savedGoal = data['goal'];
    goal = goals.contains(savedGoal) ? savedGoal as String : 'Maintain weight';

    final savedGoalWeight = _readDouble(data['goalWeight']);
    goalWeight = savedGoalWeight != null &&
            savedGoalWeight >= 30 &&
            savedGoalWeight <= 350
        ? savedGoalWeight
        : null;

    final rawHistory = data['weightHistory'];
    if (rawHistory is List) {
      final parsed = rawHistory
          .map(WeightCheckIn.fromJson)
          .whereType<WeightCheckIn>()
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      weightHistory = parsed.length > _maxWeightHistory
          ? parsed.sublist(parsed.length - _maxWeightHistory)
          : parsed;
    } else {
      weightHistory = <WeightCheckIn>[];
    }
  }

  static double? _readDouble(Object? value) {
    if (value is num && value.isFinite) return value.toDouble();
    return null;
  }

  static int? _readInt(Object? value) {
    if (value is num && value.isFinite) return value.toInt();
    return null;
  }
}

/// Grams/ounces handling shared by the scanner, manual entry, and entry editing.
enum PortionUnit {
  grams('g', 'grams'),
  ounces('oz', 'ounces');

  const PortionUnit(this.symbol, this.label);

  final String symbol;
  final String label;

  double toGrams(double amount) =>
      this == PortionUnit.ounces ? amount * gramsPerOunce : amount;

  double fromGrams(double grams) =>
      this == PortionUnit.ounces ? grams / gramsPerOunce : grams;

  /// Formats an amount that is currently expressed in this unit.
  String formatAmount(double amount) {
    if (this == PortionUnit.ounces) return _trim(amount, 1);
    return amount >= 10 ? amount.round().toString() : _trim(amount, 1);
  }

  /// Formats a gram value after converting it into this unit.
  String formatGrams(double grams) => formatAmount(fromGrams(grams));

  static String _trim(double value, int digits) {
    final text = value.toStringAsFixed(digits);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
}

/// Best-guess meal for a new entry based on the current time.
String defaultMealForNow({DateTime? now}) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 11) return 'Breakfast';
  if (hour < 16) return 'Lunch';
  if (hour < 21) return 'Dinner';
  return 'Snack';
}

/// Keeps a scanned portion within valid bounds.
double clampPortion(double value) => math.min(maxPortionGrams, math.max(1, value));
