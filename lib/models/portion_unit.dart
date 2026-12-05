import 'dart:math' as math;

const double gramsPerOunce = 28.349523125;
const double maxPortionGrams = 5000;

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

/// Keeps a scanned portion within valid bounds.
double clampPortion(double value) =>
    math.min(maxPortionGrams, math.max(1, value));
