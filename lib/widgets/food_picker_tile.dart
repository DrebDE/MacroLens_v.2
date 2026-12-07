import 'package:flutter/material.dart';

import '../models/food.dart';
import '../theme/app_colors.dart';
import '../utils/format_utils.dart';
import 'macro_progress.dart';

/// Uppercase section header used inside the food picker list.
class FoodListLabel extends StatelessWidget {
  const FoodListLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7, top: 4),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
          ),
        ),
      );
}

/// Selectable food card displaying per-100-g nutrition and serving reference.
class FoodPickerTile extends StatelessWidget {
  const FoodPickerTile({
    super.key,
    required this.food,
    required this.selected,
    required this.onTap,
  });

  final Food food;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.lime.withValues(alpha: .5) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.green : AppColors.border,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.paleGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    food.source == FoodSource.aiEstimate
                        ? Icons.center_focus_strong_rounded
                        : Icons.restaurant_rounded,
                    color: AppColors.green,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        food.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SourceTag(food.source),
                          Text(
                            '${formatWhole(food.kcal100)} kcal / 100 g',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10.5,
                            ),
                          ),
                          if (food.servingDescription.isNotEmpty)
                            Text(
                              '· ${food.servingDescription}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'P ${formatDecimal(food.protein100)} · C ${formatDecimal(food.carbs100)} · F ${formatDecimal(food.fat100)} g',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.chevron_right_rounded,
                    color: selected ? AppColors.green : AppColors.muted,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
