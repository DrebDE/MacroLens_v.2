import 'package:flutter/material.dart';

import '../models/meal_entry.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';

/// Interactive monthly calendar marking days that have saved food entries.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.entries,
    required this.onMonthChanged,
    required this.onDaySelected,
  });

  final DateTime month;
  final DateTime selectedDay;
  final List<MealEntry> entries;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final today = dateOnly(DateTime.now());
    final currentMonth = DateTime(today.year, today.month, 1);
    final canGoBack = first.isAfter(DateTime(2020, 1, 1));
    final canGoForward = first.isBefore(currentMonth);
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final leading = first.weekday - 1;
    final cells = <DateTime?>[
      ...List<DateTime?>.filled(leading, null),
      for (var day = 1; day <= daysInMonth; day++)
        DateTime(first.year, first.month, day),
    ];
    while (cells.length < 42) {
      cells.add(null);
    }
    final loggedDays = entries.map((entry) => dateOnly(entry.date)).toSet();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${monthLongNames[first.month - 1]} ${first.year}',
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _CalendarArrow(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Previous month',
              onPressed: canGoBack
                  ? () =>
                      onMonthChanged(DateTime(first.year, first.month - 1, 1))
                  : null,
            ),
            _CalendarArrow(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Next month',
              onPressed: canGoForward
                  ? () =>
                      onMonthChanged(DateTime(first.year, first.month + 1, 1))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            for (final label in weekdayLetters)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 0.95,
          ),
          itemBuilder: (context, index) {
            final date = cells[index];
            if (date == null) return const SizedBox.shrink();
            final selected = sameDay(date, selectedDay);
            final isTodayDate = sameDay(date, today);
            final logged = loggedDays.contains(date);
            final enabled = !date.isAfter(today);
            return Semantics(
              button: enabled,
              selected: selected,
              label:
                  '${monthShortNames[date.month - 1]} ${date.day}${logged ? ', food logged' : ''}',
              child: InkWell(
                onTap: enabled ? () => onDaySelected(date) : null,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.deepGreen : null,
                    borderRadius: BorderRadius.circular(10),
                    border: !selected && isTodayDate
                        ? Border.all(color: AppColors.green, width: 1.2)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${date.day}',
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : enabled
                                      ? AppColors.ink
                                      : AppColors.border,
                              fontSize: 10.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: logged
                              ? (selected ? AppColors.lime : AppColors.green)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _CalendarArrow extends StatelessWidget {
  const _CalendarArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 38,
        height: 38,
        child: IconButton(
          onPressed: onPressed,
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          icon: Icon(
            icon,
            size: 21,
            color: onPressed == null ? AppColors.border : AppColors.ink,
          ),
        ),
      );
}
