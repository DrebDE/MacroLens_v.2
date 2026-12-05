import 'package:flutter/material.dart';

import '../models/food.dart';
import '../models/meal_entry.dart';
import '../models/portion_unit.dart';
import '../models/scan_estimate.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../utils/format_utils.dart';
import 'macro_progress.dart';
import 'portion_fields.dart';
import 'portion_guide_sheet.dart';
import 'section_card.dart';

/// Banner indicating which day and meal a newly scanned/manual entry will log to.
class TargetContextPill extends StatelessWidget {
  const TargetContextPill({
    super.key,
    required this.day,
    required this.meal,
    required this.onTapDate,
  });

  final DateTime day;
  final String meal;
  final VoidCallback onTapDate;

  @override
  Widget build(BuildContext context) {
    final label = isToday(day)
        ? 'Logging for Today · $meal'
        : 'Logging for ${friendlyDayLabel(day)} · $meal';
    return Material(
      color: isToday(day) ? Colors.white : AppColors.lime,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTapDate,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday(day) ? AppColors.border : AppColors.green,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: isToday(day) ? AppColors.green : AppColors.deepGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isToday(day) ? AppColors.ink : AppColors.deepGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Text(
                'Change',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Interactive review panel for a Nouri scan before the user taps "Log food".
class ScanReviewCard extends StatelessWidget {
  const ScanReviewCard({
    super.key,
    required this.estimate,
    required this.selectedFood,
    required this.amountController,
    required this.unit,
    required this.meal,
    required this.amountGrams,
    required this.logging,
    required this.onChooseFood,
    required this.onEnterFromLabel,
    required this.onAmountChanged,
    required this.onUnitChanged,
    required this.onQuickAmount,
    required this.onMealChanged,
    required this.onLog,
  });

  final ScanEstimate estimate;
  final Food selectedFood;
  final TextEditingController amountController;
  final PortionUnit unit;
  final String meal;
  final double? amountGrams;
  final bool logging;
  final VoidCallback onChooseFood;
  final VoidCallback onEnterFromLabel;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<PortionUnit> onUnitChanged;
  final ValueChanged<double> onQuickAmount;
  final ValueChanged<String> onMealChanged;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final low = estimate.portionLowG;
    final high = estimate.portionHighG;
    final guess = estimate.portionGuessG;
    final amount = amountGrams ?? 0;
    final sourceText = switch (selectedFood.source) {
      FoodSource.aiEstimate => 'Estimated by Nouri (no catalog match)',
      FoodSource.custom => 'Your custom food',
      FoodSource.catalog => 'Matched from local food catalog',
    };

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Review scan',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SourceTag(selectedFood.source),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            selectedFood.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sourceText,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.lime.withValues(alpha: .75),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'About ${unit.formatGrams(guess)} ${unit.symbol}',
                  style: const TextStyle(
                    color: AppColors.deepGreen,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Likely range: ${formatPortionRange(low, high, unit)}. Adjust to match what you ate.',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (estimate.isPackaged) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onEnterFromLabel,
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Enter nutrition from package label'),
            ),
          ],
          const SizedBox(height: 13),
          const Text(
            'Food',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: AppColors.paleGreen,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onChooseFood,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Change food',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            selectedFood.source == FoodSource.aiEstimate
                                ? 'Search the catalog, enter from a label, or keep Nouri’s estimate.'
                                : 'Search the catalog, enter from a label, or use Nouri’s estimate.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.green,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Estimated portion',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PortionGuideButton(
                onTap: () => showPortionGuide(
                  context,
                  unit: unit,
                  onPickGrams: onQuickAmount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          PortionUnitFields(
            controller: amountController,
            unit: unit,
            unitFieldKey: ValueKey<String>('scan_unit_${unit.name}'),
            amountLabel: 'Portion',
            onAmountChanged: onAmountChanged,
            onUnitChanged: onUnitChanged,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _PortionChip(
                label: 'Low ${unit.formatGrams(low)} ${unit.symbol}',
                onTap: () => onQuickAmount(low),
              ),
              _PortionChip(
                label: 'About ${unit.formatGrams(guess)} ${unit.symbol}',
                onTap: () => onQuickAmount(guess),
                emphasized: true,
              ),
              _PortionChip(
                label: 'High ${unit.formatGrams(high)} ${unit.symbol}',
                onTap: () => onQuickAmount(high),
              ),
            ],
          ),
          const SizedBox(height: 13),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(meal),
            initialValue: meal,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Meal',
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
            items: mealCategories
                .map(
                  (category) => DropdownMenuItem<String>(
                    value: category,
                    child: Text(category),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) onMealChanged(value);
            },
          ),
          const SizedBox(height: 12),
          Text(
            amount > 0 ? 'Nutrition for ${formatGrams(amount)}' : 'Nutrition',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          if (amount > 0 && amount <= maxPortionGrams)
            NutritionTiles(food: selectedFood, grams: amount)
          else
            const InfoNote(
              icon: Icons.straighten_rounded,
              text: 'Enter a valid portion to see calories and macros.',
            ),
          const SizedBox(height: 9),
          const Text(
            'Portions and nutrition are estimates. Adjust the food or amount before logging.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: FilledButton.icon(
              onPressed: logging ? null : onLog,
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: const Text('Log food'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PortionChip extends StatelessWidget {
  const _PortionChip({
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => ActionChip(
        onPressed: onTap,
        label: Text(label),
        labelStyle: TextStyle(
          color: emphasized ? AppColors.deepGreen : AppColors.muted,
          fontSize: 10.5,
          fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
        ),
        backgroundColor: emphasized ? AppColors.lime : Colors.white,
        side: BorderSide(
          color: emphasized ? AppColors.green : AppColors.border,
        ),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      );
}
