import 'package:flutter/material.dart';

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../models/meal_entry.dart';
import '../models/portion_unit.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../utils/format_utils.dart';
import '../utils/validators.dart';
import '../widgets/macro_progress.dart';
import '../widgets/portion_fields.dart';
import '../widgets/portion_guide_sheet.dart';
import '../widgets/section_card.dart';
import 'food_picker_screen.dart';

/// Lets a user edit an existing logged meal (food, portion, unit, meal, date).
class EditEntryScreen extends StatefulWidget {
  const EditEntryScreen({
    super.key,
    required this.entry,
    this.catalog,
    this.customFoods = const [],
    this.recentFoods = const [],
  });

  final MealEntry entry;
  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final List<Food> recentFoods;

  @override
  State<EditEntryScreen> createState() => _EditEntryScreenState();
}

class _EditEntryScreenState extends State<EditEntryScreen> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController amount = TextEditingController(
    text: PortionUnit.grams.formatGrams(widget.entry.grams),
  );

  late Food selectedFood = widget.entry.food;
  late String meal = widget.entry.category;
  late DateTime selectedDay = dateOnly(widget.entry.date);
  PortionUnit unit = PortionUnit.grams;
  bool saving = false;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  double? _enteredGrams() {
    final parsed = parseNumericInput(amount.text);
    if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
    final grams = unit.toGrams(parsed);
    if (!grams.isFinite || grams < 1 || grams > maxPortionGrams) return null;
    return grams;
  }

  Future<void> _chooseFood() async {
    final result = await Navigator.of(context).push<FoodPickerResult>(
      MaterialPageRoute<FoodPickerResult>(
        fullscreenDialog: true,
        builder: (_) => FoodPickerScreen(
          catalog: widget.catalog,
          customFoods: widget.customFoods,
          recentFoods: widget.recentFoods,
          selected: selectedFood,
          allowEnterFromLabel: false,
        ),
      ),
    );
    if (result?.food == null || !mounted) return;
    setState(() => selectedFood = result!.food!);
  }

  Future<void> _chooseDate() async {
    final picked = await pickDay(context, selectedDay);
    if (picked == null || !mounted) return;
    setState(() => selectedDay = dateOnly(picked));
  }

  void _save() {
    if (saving) return;
    if (!(formKey.currentState?.validate() ?? false)) return;
    final grams = _enteredGrams();
    if (grams == null) return;
    saving = true;
    final updatedDate = sameDay(selectedDay, widget.entry.date)
        ? widget.entry.date
        : entryDateForDay(selectedDay);
    Navigator.of(context).pop(
      widget.entry.copyWith(
        food: selectedFood,
        grams: grams,
        category: meal,
        date: updatedDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grams = _enteredGrams();
    return Scaffold(
      appBar: AppBar(title: const Text('Edit entry')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
          children: [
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
                onTap: _chooseFood,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(13),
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
                            Text(
                              selectedFood.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${formatWhole(selectedFood.kcal100)} kcal / 100 g · Tap to change',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.green,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Portion',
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
                    onPickGrams: (g) =>
                        setState(() => amount.text = unit.formatGrams(g)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            PortionUnitFields(
              controller: amount,
              unit: unit,
              amountLabel: 'Amount',
              onAmountChanged: (_) => setState(() {}),
              onUnitChanged: (newUnit) {
                final parsed = parseNumericInput(amount.text);
                setState(() {
                  if (parsed != null && parsed > 0) {
                    amount.text = newUnit.formatGrams(unit.toGrams(parsed));
                  }
                  unit = newUnit;
                });
              },
              validator: (value) {
                final parsed = parseNumericInput(value ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'Enter a portion greater than 0.';
                }
                final converted = unit.toGrams(parsed);
                if (converted < 1 || converted > maxPortionGrams) {
                  return 'Use 1–5,000 g.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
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
              onChanged: (value) => setState(() => meal = value ?? meal),
            ),
            const SizedBox(height: 12),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: _chooseDate,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        color: AppColors.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Date',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              '${friendlyDayLabel(selectedDay)} · ${dateLong(selectedDay)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (grams != null)
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Updated nutrition',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          formatGrams(grams),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    NutritionTiles(food: selectedFood, grams: grams),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Save changes'),
          ),
        ),
      ),
    );
  }
}

Future<void> openEditEntry(
  BuildContext context, {
  required MealEntry entry,
  required ValueChanged<MealEntry> onUpdate,
  FoodCatalog? catalog,
  List<Food> customFoods = const [],
  List<Food> recentFoods = const [],
}) async {
  final updated = await Navigator.of(context).push<MealEntry>(
    MaterialPageRoute<MealEntry>(
      fullscreenDialog: true,
      builder: (_) => EditEntryScreen(
        entry: entry,
        catalog: catalog,
        customFoods: customFoods,
        recentFoods: recentFoods,
      ),
    ),
  );
  if (updated != null && context.mounted) {
    onUpdate(updated);
  }
}
