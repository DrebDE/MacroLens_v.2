import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/date_utils.dart';

/// Day stepper and date-picker bar displayed on Today.
class DateNavigator extends StatelessWidget {
  const DateNavigator({
    super.key,
    required this.day,
    required this.onChanged,
  });

  final DateTime day;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final selected = dateOnly(day);
    final canGoBack = !selected.isBefore(DateTime(2020, 1, 1));
    final canGoForward = selected.isBefore(today);
    final label = isToday(selected)
        ? 'Today · ${monthDay(selected)}'
        : isYesterday(selected)
            ? 'Yesterday · ${monthDay(selected)}'
            : dateLong(selected);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _DayArrow(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Previous day',
            onPressed: canGoBack
                ? () => onChanged(selected.subtract(const Duration(days: 1)))
                : null,
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () async {
                final picked = await pickDay(context, selected);
                if (picked != null) onChanged(dateOnly(picked));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 15,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _DayArrow(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Next day',
            onPressed: canGoForward
                ? () => onChanged(selected.add(const Duration(days: 1)))
                : null,
          ),
        ],
      ),
    );
  }
}

class _DayArrow extends StatelessWidget {
  const _DayArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        padding: EdgeInsets.zero,
        icon: Icon(
          icon,
          size: 22,
          color: onPressed == null ? AppColors.border : AppColors.ink,
        ),
      );
}
