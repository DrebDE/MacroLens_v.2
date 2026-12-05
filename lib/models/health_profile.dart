import 'weight_check_in.dart';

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
