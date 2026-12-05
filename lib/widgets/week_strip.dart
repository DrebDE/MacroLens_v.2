import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/meal_entry.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../utils/format_utils.dart';

/// Interactive 7-day calorie bar strip shown in the weekly summary card.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.day,
    required this.entries,
    required this.goal,
    required this.onSelect,
  });

  final DateTime day;
  final List<MealEntry> entries;
  final double goal;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final weekStart = startOfWeek(day);
    final today = dateOnly(DateTime.now());
    final days = List.generate(
      7,
      (index) => weekStart.add(Duration(days: index)),
    );
    final totals = days.map((candidate) {
      return entries
          .where((entry) => sameDay(entry.date, candidate))
          .fold<double>(0, (sum, entry) => sum + entry.kcal);
    }).toList();
    final maxLogged =
        totals.fold<double>(0, (maximum, value) => math.max(maximum, value));

    return SizedBox(
      height: 132,
      child: Row(
        children: List.generate(7, (index) {
          final candidate = days[index];
          final selected = sameDay(candidate, day);
          final enabled = !dateOnly(candidate).isAfter(today);
          final ratio = goal > 0
              ? (totals[index] / goal).clamp(0.0, 1.0).toDouble()
              : (maxLogged > 0 ? totals[index] / maxLogged : 0.0);
          final barHeight =
              totals[index] <= 0 ? 0.0 : math.max(0.05, ratio).toDouble();
          return Expanded(
            child: Semantics(
              button: enabled,
              selected: selected,
              label:
                  '${dateLong(candidate)}, ${formatWhole(totals[index])} calories',
              child: InkWell(
                onTap: enabled ? () => onSelect(dateOnly(candidate)) : null,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: barHeight),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 350),
                            curve: Curves.easeOutCubic,
                            builder: (context, animatedBar, _) =>
                                FractionallySizedBox(
                              heightFactor: animatedBar,
                              widthFactor: 0.56,
                              child: AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.deepGreen
                                      : enabled
                                          ? AppColors.green
                                              .withValues(alpha: .35)
                                          : AppColors.border,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: selected
                            ? BoxDecoration(
                                color: AppColors.lime,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.green,
                                  width: 1.3,
                                ),
                              )
                            : null,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            weekdayLetters[index],
                            style: TextStyle(
                              color: selected
                                  ? AppColors.deepGreen
                                  : AppColors.muted,
                              fontSize: 9.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${candidate.day}',
                          style: TextStyle(
                            color: selected ? AppColors.ink : AppColors.muted,
                            fontSize: 9.5,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
