import '../models/portion_unit.dart';

String formatWhole(num value) {
  final rounded = value.round();
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return rounded < 0 ? '-$buffer' : buffer.toString();
}

String formatDecimal(double value, {int digits = 1}) =>
    value.toStringAsFixed(digits);

String formatGrams(double grams) => '${PortionUnit.grams.formatGrams(grams)} g';

String formatPortionRange(double low, double high, PortionUnit unit) =>
    '${unit.formatGrams(low)}–${unit.formatGrams(high)} ${unit.symbol}';
