import 'package:flutter/material.dart';

import '../models/food.dart';
import '../models/meal_entry.dart';
import '../theme/app_colors.dart';
import '../utils/format_utils.dart';
import 'macro_progress.dart';
import 'section_card.dart';

/// A single logged food row inside a meal card with edit and remove actions.
class FoodRow extends StatelessWidget {
  const FoodRow({
    super.key,
    required this.entry,
    this.onEdit,
    this.onRemove,
  });

  final MealEntry entry;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          entry.food.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        if (entry.food.source != FoodSource.catalog)
                          SourceTag(entry.food.source),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${formatGrams(entry.grams)} · P ${formatDecimal(entry.protein)} · C ${formatDecimal(entry.carbs)} · F ${formatDecimal(entry.fat)} g',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${formatWhole(entry.kcal)} kcal',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onEdit != null)
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: IconButton(
                            onPressed: onEdit,
                            tooltip: 'Edit ${entry.food.name}',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                      if (onRemove != null)
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: IconButton(
                            onPressed: onRemove,
                            tooltip: 'Remove ${entry.food.name}',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

/// Meal section card (Breakfast, Lunch, Dinner, or Snack) with subtotal and rows.
class MealSection extends StatelessWidget {
  const MealSection({
    super.key,
    required this.name,
    required this.entries,
    required this.onAdd,
    required this.onRemove,
    this.onEdit,
  });

  final String name;
  final List<MealEntry> entries;
  final VoidCallback onAdd;
  final ValueChanged<MealEntry> onRemove;
  final ValueChanged<MealEntry>? onEdit;

  @override
  Widget build(BuildContext context) {
    final kcal = entries.fold<double>(0, (sum, entry) => sum + entry.kcal);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${formatWhole(kcal)} kcal',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10.5,
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton(
                    onPressed: onAdd,
                    tooltip: 'Add food to $name',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.add_rounded,
                      size: 21,
                      color: AppColors.green,
                    ),
                  ),
                ),
              ],
            ),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 7, top: 1),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Nothing logged yet',
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ),
              )
            else
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                FoodRow(
                  entry: entries[i],
                  onEdit: onEdit == null ? null : () => onEdit!(entries[i]),
                  onRemove: () => onRemove(entries[i]),
                ),
              ],
          ],
        ),
      ),
    );
  }
}
