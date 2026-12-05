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
