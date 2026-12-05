/// Parses decimal numbers entered with either `.` or `,` separators.
double? parseNumericInput(String value) =>
    double.tryParse(value.trim().replaceAll(',', '.'));

/// Basic format check for email addresses in the device-local demo auth forms.
bool isValidEmail(String value) {
  final text = value.trim();
  return RegExp(
    r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$",
  ).hasMatch(text);
}
