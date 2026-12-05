import 'package:flutter/material.dart';

import '../models/food.dart';
import '../theme/app_colors.dart';
import '../utils/format_utils.dart';

/// Animated horizontal progress bar for a single macronutrient.
class MacroProgress extends StatelessWidget {
  const MacroProgress({
    super.key,
    required this.label,
    required this.value,
    required this.goal,
    required this.color,
  });

  final String label;
  final double value;
  final double goal;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  goal > 0
                      ? '${formatWhole(value)} / ${formatWhole(goal)} g'
                      : '${formatWhole(value)} g',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                end: goal <= 0
                    ? 0.0
                    : (value / goal).clamp(0.0, 1.0).toDouble(),
              ),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, _) => LinearProgressIndicator(
                value: animatedValue,
                minHeight: 6,
                backgroundColor: AppColors.border,
                color: color,
              ),
            ),
          ),
        ],
      );
}

/// Compact logged-only macronutrient column shown when daily targets are hidden.
class MacroStat extends StatelessWidget {
  const MacroStat({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${formatDecimal(value)} g',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
}

/// Four-metric nutrition preview (Calories, Protein, Carbs, Fat) that adapts
/// between a 4-column row and a 2x2 grid on narrow phones with enlarged text.
class NutritionTiles extends StatelessWidget {
  const NutritionTiles({super.key, required this.food, required this.grams});

  final Food food;
  final double grams;

  @override
  Widget build(BuildContext context) {
    final metrics = <(String, String, String)>[
      ('Calories', formatWhole(food.kcalFor(grams)), 'kcal'),
      ('Protein', formatDecimal(food.proteinFor(grams)), 'g'),
      ('Carbs', formatDecimal(food.carbsFor(grams)), 'g'),
      ('Fat', formatDecimal(food.fatFor(grams)), 'g'),
    ];
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final useGrid = constraints.maxWidth < 260 ||
            (constraints.maxWidth < 300 && textScale >= 1.25);
        if (useGrid) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _NutritionTile(
                      label: metrics[0].$1,
                      value: metrics[0].$2,
                      unit: metrics[0].$3,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _NutritionTile(
                      label: metrics[1].$1,
                      value: metrics[1].$2,
                      unit: metrics[1].$3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _NutritionTile(
                      label: metrics[2].$1,
                      value: metrics[2].$2,
                      unit: metrics[2].$3,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _NutritionTile(
                      label: metrics[3].$1,
                      value: metrics[3].$2,
                      unit: metrics[3].$3,
                    ),
                  ),
                ],
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < metrics.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _NutritionTile(
                  label: metrics[i].$1,
                  value: metrics[i].$2,
                  unit: metrics[i].$3,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _NutritionTile extends StatelessWidget {
  const _NutritionTile({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.paleGreen,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: const TextStyle(
                  color: AppColors.deepGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              unit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 8.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 9,
              ),
            ),
          ],
        ),
      );
}

/// Small badge indicating whether a food came from the catalog, Nouri, or custom input.
class SourceTag extends StatelessWidget {
  const SourceTag(this.source, {super.key});

  final FoodSource source;

  @override
  Widget build(BuildContext context) {
    final label = switch (source) {
      FoodSource.aiEstimate => 'Nouri estimate',
      FoodSource.custom => 'Custom',
      FoodSource.catalog => 'Catalog',
    };
    final background = switch (source) {
      FoodSource.aiEstimate => AppColors.lime,
      FoodSource.custom => const Color(0xFFF0F1E9),
      FoodSource.catalog => AppColors.paleGreen,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
