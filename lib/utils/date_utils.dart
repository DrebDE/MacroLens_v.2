import 'package:flutter/material.dart';

const weekdayLetters = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const weekdayShortNames = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const monthShortNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const monthLongNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool isToday(DateTime value) => sameDay(value, DateTime.now());

bool isYesterday(DateTime value) =>
    sameDay(value, dateOnly(DateTime.now()).subtract(const Duration(days: 1)));

String friendlyDayLabel(DateTime value) {
  if (isToday(value)) return 'Today';
  if (isYesterday(value)) return 'Yesterday';
  return dateLong(value);
}

DateTime startOfWeek(DateTime value) {
  final day = dateOnly(value);
  return day.subtract(Duration(days: day.weekday - 1));
}

String dateLong(DateTime value, {bool includeYear = false}) {
  final year =
      includeYear || value.year != DateTime.now().year ? ', ${value.year}' : '';
  return '${weekdayShortNames[value.weekday - 1]}, ${monthShortNames[value.month - 1]} ${value.day}$year';
}

String monthDay(DateTime value) =>
    '${monthShortNames[value.month - 1]} ${value.day}';

String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 17) return 'Good afternoon';
  return 'Good evening';
}

/// Builds an entry timestamp for [targetDay]: uses the current clock time when
/// [targetDay] is today, or noon on [targetDay] for past dates.
DateTime entryDateForDay(DateTime targetDay) {
  final today = dateOnly(DateTime.now());
  final selected = dateOnly(targetDay);
  if (sameDay(today, selected)) return DateTime.now();
  return DateTime(selected.year, selected.month, selected.day, 12);
}

Future<DateTime?> pickDay(BuildContext context, DateTime current) {
  final today = dateOnly(DateTime.now());
  final safeCurrent = current.isAfter(today) ? today : current;
  return showDatePicker(
    context: context,
    initialDate: safeCurrent,
    firstDate: DateTime(2020),
    lastDate: today,
    helpText: 'Select a day',
  );
}
