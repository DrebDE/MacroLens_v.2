import 'package:flutter/material.dart';

import '../catalog.dart';
import '../models.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'food_picker_page.dart';

enum ManualEntryMode { catalog, custom }

/// Reusable offline manual entry form supporting both catalog selection and
/// custom foods entered from nutrition labels ("per serving").
///
/// The final confirmation button is always "Log food" and is protected against
/// accidental double taps.
class ManualEntryForm extends StatefulWidget {
  const ManualEntryForm({
    super.key,
    required this.day,
    required this.initialMeal,
    required this.onLog,
    this.onSaveCustomFood,
    this.onDayChanged,
    this.onMealChanged,
    this.catalog,
    this.customFoods = const [],
    this.initialFood,
    this.initialMode = ManualEntryMode.catalog,
    this.initialCustomName = '',
    this.embedSubmitButton = true,
  });

  final DateTime day;
  final String initialMeal;
  final ValueChanged<MealEntry> onLog;
  final ValueChanged<Food>? onSaveCustomFood;
  final ValueChanged<DateTime>? onDayChanged;
  final ValueChanged<String>? onMealChanged;
  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final Food? initialFood;
  final ManualEntryMode initialMode;
  final String initialCustomName;
  final bool embedSubmitButton;

  @override
  State<ManualEntryForm> createState() => ManualEntryFormState();
}

class ManualEntryFormState extends State<ManualEntryForm> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.initialCustomName);
  final servingAmount = TextEditingController(text: '100');
  final calories = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  final amount = TextEditingController(text: '100');

  late ManualEntryMode mode = widget.initialMode;
  late Food? selectedFood = widget.initialFood;
  late String meal = normalizeMealCategory(widget.initialMeal);
  late DateTime selectedDay = dateOnly(widget.day);
  PortionUnit servingUnit = PortionUnit.grams;
  PortionUnit unit = PortionUnit.grams;
  String? selectionError;
  bool _submitting = false;

  @override
  void didUpdateWidget(covariant ManualEntryForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!sameDay(widget.day, oldWidget.day)) {
      selectedDay = dateOnly(widget.day);
    }
    if (widget.initialMeal != oldWidget.initialMeal) {
      meal = normalizeMealCategory(widget.initialMeal);
    }
    if (widget.initialMode != oldWidget.initialMode) {
      mode = widget.initialMode;
    }
    if (widget.initialCustomName != oldWidget.initialCustomName &&
        widget.initialCustomName.isNotEmpty &&
        name.text.trim().isEmpty) {
      name.text = widget.initialCustomName;
    }
  }

  @override
  void dispose() {
    name.dispose();
    servingAmount.dispose();
    calories.dispose();
    protein.dispose();
    carbs.dispose();
    fat.dispose();
    amount.dispose();
    super.dispose();
  }

  double? _parseNumber(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  double? _servingGrams() {
    final value = _parseNumber(servingAmount.text);
    if (value == null || !value.isFinite || value <= 0) return null;
    final grams = servingUnit.toGrams(value);
    if (!grams.isFinite || grams < 1 || grams > maxPortionGrams) return null;
    return grams;
  }

  Food? previewFood() {
    if (mode == ManualEntryMode.catalog) return selectedFood;
    final foodName = name.text.trim();
    final serving = _servingGrams();
    final kcalValue = _parseNumber(calories.text);
    final proteinValue = _parseNumber(protein.text);
    final carbsValue = _parseNumber(carbs.text);
    final fatValue = _parseNumber(fat.text);
    // Never treat blank/missing nutrition fields as zero.
    if (serving == null ||
        kcalValue == null ||
        proteinValue == null ||
        carbsValue == null ||
        fatValue == null) {
      return null;
    }
    return Food.fromServing(
      name: foodName,
      servingGrams: serving,
      calories: kcalValue,
      protein: proteinValue,
      carbs: carbsValue,
      fat: fatValue,
    );
  }

  double? previewGrams() {
    final value = _parseNumber(amount.text);
    if (value == null || !value.isFinite || value <= 0) return null;
    final grams = unit.toGrams(value);
    if (!grams.isFinite || grams < 1 || grams > maxPortionGrams) return null;
    return grams;
  }

  Future<void> chooseFood() async {
    final result = await Navigator.of(context).push<FoodPickerResult>(
      MaterialPageRoute<FoodPickerResult>(
        fullscreenDialog: true,
        builder: (_) => FoodPickerPage(
          catalog: widget.catalog,
          customFoods: widget.customFoods,
          selected: selectedFood,
          allowEnterFromLabel: true,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.enterCustom) {
      setState(() {
        mode = ManualEntryMode.custom;
        selectionError = null;
      });
      return;
    }
    if (result.food == null) return;
    setState(() {
      selectedFood = result.food;
      selectionError = null;
    });
  }

  Future<void> _pickEntryDay() async {
    final picked = await pickDay(context, selectedDay);
    if (picked == null || !mounted) return;
    final normalized = dateOnly(picked);
    setState(() => selectedDay = normalized);
    widget.onDayChanged?.call(normalized);
  }

  void resetForm() {
    setState(() {
      selectedFood = null;
      selectionError = null;
      name.clear();
      servingAmount.text = '100';
      calories.clear();
      protein.clear();
      carbs.clear();
      fat.clear();
      amount.text = '100';
      servingUnit = PortionUnit.grams;
      unit = PortionUnit.grams;
      _submitting = false;
    });
  }

  void submit() {
    if (_submitting) return;
    final valid = formKey.currentState?.validate() ?? false;
    if (mode == ManualEntryMode.catalog && selectedFood == null) {
      setState(() => selectionError = 'Choose a food from the catalog.');
      return;
    }
    if (!valid) return;

    final food = previewFood();
    if (food == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Check the serving size and nutrition values for this food.',
            ),
          ),
        );
      return;
    }
    final grams = previewGrams();
    if (grams == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Enter a portion from 1 to 5,000 g.')),
        );
      return;
    }

    _submitting = true;
    if (mode == ManualEntryMode.custom) {
      widget.onSaveCustomFood?.call(food);
    }
    final entry = MealEntry(
      food: food,
      grams: grams,
      category: meal,
      date: entryDateForDay(selectedDay),
    );
    widget.onLog(entry);
    // Reset submitting after frame so the form is safe if kept mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        resetForm();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final food = previewFood();
    final grams = previewGrams();
    final servingHint =
        mode == ManualEntryMode.catalog ? selectedFood?.servingGrams : null;
    final servingLabel =
        mode == ManualEntryMode.catalog ? selectedFood?.servingLabel ?? '' : '';

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<ManualEntryMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<ManualEntryMode>(
                value: ManualEntryMode.catalog,
                label: Text('Catalog'),
                icon: Icon(Icons.restaurant_menu_rounded, size: 17),
              ),
              ButtonSegment<ManualEntryMode>(
                value: ManualEntryMode.custom,
                label: Text('Custom / label'),
                icon: Icon(Icons.edit_note_rounded, size: 18),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) => setState(() {
              mode = selection.first;
              selectionError = null;
            }),
          ),
          const SizedBox(height: 14),
          if (mode == ManualEntryMode.catalog)
            _CatalogChoice(
              food: selectedFood,
              error: selectionError,
              onTap: chooseFood,
            )
          else ...[
            TextFormField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 120,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Food name',
                hintText: 'e.g., Granola bar or homemade soup',
                counterText: '',
                prefixIcon: Icon(Icons.restaurant_rounded),
              ),
              validator: (value) => Food.validName(value ?? '')
                  ? null
                  : 'Enter a food name (120 characters or fewer).',
            ),
            const SizedBox(height: 14),
            const Text(
              'Serving size on label',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            PortionUnitFields(
              controller: servingAmount,
              unit: servingUnit,
              unitFieldKey: ValueKey<String>('serving_${servingUnit.name}'),
              amountLabel: 'Serving size',
              prefixIcon: Icons.straighten_rounded,
              textInputAction: TextInputAction.next,
              onAmountChanged: (_) => setState(() {}),
              onUnitChanged: (value) {
                final parsed = _parseNumber(servingAmount.text);
                setState(() {
                  if (parsed != null && parsed > 0) {
                    servingAmount.text = value.formatGrams(
                      servingUnit.toGrams(parsed),
                    );
                  }
                  servingUnit = value;
                });
              },
              validator: (value) {
                final parsed = _parseNumber(value ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'Enter a serving size.';
                }
                final converted = servingUnit.toGrams(parsed);
                if (converted < 1 || converted > maxPortionGrams) {
                  return 'Use 1–5,000 g.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const Text(
              'Nutrition per serving',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ResponsiveFieldPair(
              minSideBySideWidth: 290,
              first: TextFormField(
                controller: calories,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Calories',
                  suffixText: 'kcal',
                ),
                validator: (value) {
                  final parsed = _parseNumber(value ?? '');
                  if (parsed == null || parsed < 0 || parsed > 10000) {
                    return 'Use 0–10,000.';
                  }
                  return null;
                },
              ),
              second: TextFormField(
                controller: protein,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Protein',
                  suffixText: 'g',
                ),
                validator: (value) {
                  final parsed = _parseNumber(value ?? '');
                  if (parsed == null || parsed < 0 || parsed > 1000) {
                    return 'Enter protein.';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 10),
            ResponsiveFieldPair(
              minSideBySideWidth: 290,
              first: TextFormField(
                controller: carbs,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Carbs',
                  suffixText: 'g',
                ),
                validator: (value) {
                  final parsed = _parseNumber(value ?? '');
                  if (parsed == null || parsed < 0 || parsed > 1000) {
                    return 'Enter carbs.';
                  }
                  return null;
                },
              ),
              second: TextFormField(
                controller: fat,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Fat',
                  suffixText: 'g',
                ),
                validator: (value) {
                  final parsed = _parseNumber(value ?? '');
                  if (parsed == null || parsed < 0 || parsed > 1000) {
                    return 'Enter fat.';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter the values from the package label for one serving. MacroLens calculates the portion you ate automatically.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Amount eaten',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          PortionUnitFields(
            controller: amount,
            unit: unit,
            unitFieldKey: ValueKey<String>('eaten_${unit.name}'),
            amountLabel: 'Amount',
            prefixIcon: Icons.scale_outlined,
            textInputAction: TextInputAction.done,
            onAmountChanged: (_) => setState(() {}),
            onUnitChanged: (value) {
              final parsed = _parseNumber(amount.text);
              setState(() {
                if (parsed != null && parsed > 0) {
                  amount.text = value.formatGrams(unit.toGrams(parsed));
                }
                unit = value;
              });
            },
            validator: (value) {
              final parsed = _parseNumber(value ?? '');
              if (parsed == null || parsed <= 0) {
                return 'Enter an amount.';
              }
              final converted = unit.toGrams(parsed);
              if (converted < 1 || converted > maxPortionGrams) {
                return 'Use 1–5,000 g.';
              }
              return null;
            },
          ),
          if (servingHint != null && servingHint > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  onPressed: () => setState(
                    () => amount.text = unit.formatGrams(servingHint),
                  ),
                  label: Text(
                    servingLabel.isEmpty
                        ? '1 serving (${unit.formatGrams(servingHint)} ${unit.symbol})'
                        : '$servingLabel (${unit.formatGrams(servingHint)} ${unit.symbol})',
                  ),
                  labelStyle: const TextStyle(
                    color: AppColors.deepGreen,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                  backgroundColor: AppColors.lime,
                  side: const BorderSide(color: AppColors.green),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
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
              if (value == null) return;
              setState(() => meal = value);
              widget.onMealChanged?.call(value);
            },
          ),
          const SizedBox(height: 10),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: _pickEntryDay,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 19,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isToday(selectedDay)
                            ? 'Date: Today · ${monthDay(selectedDay)}'
                            : 'Date: ${friendlyDayLabel(selectedDay)} (${dateLong(selectedDay)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (food != null && grams != null) ...[
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Nutrition preview',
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
                  NutritionTiles(food: food, grams: grams),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else if (mode == ManualEntryMode.custom) ...[
            const InfoNote(
              icon: Icons.calculate_outlined,
              text:
                  'Fill in the food name, serving size, and all four nutrition values to preview the amount eaten.',
            ),
            const SizedBox(height: 12),
          ],
          if (widget.embedSubmitButton) ...[
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _submitting ? null : submit,
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const Text('Log food'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Full-screen wrapper around [ManualEntryForm] for direct standalone usage.
class ManualAddPage extends StatefulWidget {
  const ManualAddPage({
    super.key,
    required this.day,
    this.initialMeal = 'Snack',
    this.initialFood,
    this.initialMode = ManualEntryMode.catalog,
    this.catalog,
    this.customFoods = const [],
    this.onSaveCustomFood,
  });

  final DateTime day;
  final String initialMeal;
  final Food? initialFood;
  final ManualEntryMode initialMode;
  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final ValueChanged<Food>? onSaveCustomFood;

  @override
  State<ManualAddPage> createState() => _ManualAddPageState();
}

class _ManualAddPageState extends State<ManualAddPage> {
  final _formKey = GlobalKey<ManualEntryFormState>();

  @override
  Widget build(BuildContext context) {
    final dayText = isToday(widget.day)
        ? 'today'
        : friendlyDayLabel(widget.day).toLowerCase();
    return Scaffold(
      appBar: AppBar(title: const Text('Manual entry')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
        children: [
          Text(
            'Adding to $dayText. Nutrition updates as you type.',
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          ManualEntryForm(
            key: _formKey,
            day: widget.day,
            initialMeal: widget.initialMeal,
            initialFood: widget.initialFood,
            initialMode: widget.initialMode,
            catalog: widget.catalog,
            customFoods: widget.customFoods,
            onSaveCustomFood: widget.onSaveCustomFood,
            embedSubmitButton: false,
            onLog: (entry) => Navigator.of(context).pop(entry),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: () => _formKey.currentState?.submit(),
            icon: const Icon(Icons.playlist_add_check_rounded),
            label: const Text('Log food'),
          ),
        ),
      ),
    );
  }
}

class _CatalogChoice extends StatelessWidget {
  const _CatalogChoice({
    required this.food,
    required this.error,
    required this.onTap,
  });

  final Food? food;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: food == null
                ? Colors.white
                : AppColors.lime.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: error == null ? AppColors.border : AppColors.danger,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.paleGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.restaurant_menu_rounded,
                        color: AppColors.green,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            food?.name ?? 'Choose a food',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            food == null
                                ? 'Search the local food catalog'
                                : '${formatWhole(food!.kcal100)} kcal · P ${formatDecimal(food!.protein100)} · C ${formatDecimal(food!.carbs100)} · F ${formatDecimal(food!.fat100)} g per 100 g',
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
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                error!,
                style: const TextStyle(color: AppColors.danger, fontSize: 11),
              ),
            ),
        ],
      );
}
