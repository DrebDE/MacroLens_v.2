import 'package:flutter/material.dart';

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../theme/app_colors.dart';
import '../widgets/food_picker_tile.dart';
import '../widgets/section_card.dart';

/// Returned by [FoodPickerScreen] when the user picks a food or chooses label entry.
class FoodPickerResult {
  const FoodPickerResult({this.food, this.enterCustom = false});

  final Food? food;
  final bool enterCustom;
}

/// Offline searchable food selector with Recently Logged and Nouri estimate sections.
class FoodPickerScreen extends StatefulWidget {
  const FoodPickerScreen({
    super.key,
    this.catalog,
    this.customFoods = const [],
    this.recentFoods = const [],
    this.aiEstimate,
    this.selected,
    this.allowEnterFromLabel = true,
  });

  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final List<Food> recentFoods;
  final Food? aiEstimate;
  final Food? selected;
  final bool allowEnterFromLabel;

  @override
  State<FoodPickerScreen> createState() => _FoodPickerScreenState();
}

class _FoodPickerScreenState extends State<FoodPickerScreen> {
  final search = TextEditingController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void choose(Food food) =>
      Navigator.of(context).pop(FoodPickerResult(food: food));

  void enterCustomLabel() =>
      Navigator.of(context).pop(const FoodPickerResult(enterCustom: true));

  @override
  Widget build(BuildContext context) {
    final activeCatalog = widget.catalog ?? FoodCatalog.active;
    final normalized = normalizeFoodText(query);
    final matchesAi = widget.aiEstimate != null &&
        (normalized.isEmpty ||
            normalizeFoodText(widget.aiEstimate!.name).contains(normalized));
    final matchingRecent = widget.recentFoods.where((food) {
      if (normalized.isEmpty) return true;
      return normalizeFoodText(food.name).contains(normalized) ||
          food.aliases.any((a) => normalizeFoodText(a).contains(normalized));
    }).toList();
    final results = activeCatalog.search(
      query,
      customFoods: widget.customFoods,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Choose food')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: TextField(
              controller: search,
              onChanged: (value) => setState(() => query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search foods (e.g., rice, chicken, adobo)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          search.clear();
                          setState(() => query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
              children: [
                if (matchesAi) ...[
                  const FoodListLabel('From this scan'),
                  FoodPickerTile(
                    food: widget.aiEstimate!,
                    selected: widget.aiEstimate == widget.selected,
                    onTap: () => choose(widget.aiEstimate!),
                  ),
                  const SizedBox(height: 14),
                ],
                if (matchingRecent.isNotEmpty) ...[
                  const FoodListLabel('Recently logged'),
                  for (final food in matchingRecent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FoodPickerTile(
                        food: food,
                        selected: food == widget.selected,
                        onTap: () => choose(food),
                      ),
                    ),
                  const SizedBox(height: 6),
                ],
                if (widget.allowEnterFromLabel) ...[
                  Material(
                    color: AppColors.paleGreen,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: enterCustomLabel,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.edit_note_rounded,
                              color: AppColors.green,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Enter from package label or custom food',
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.green,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                FoodListLabel(
                  query.trim().isEmpty
                      ? 'Food catalog (${results.length} shown)'
                      : 'Matching foods (${results.length})',
                ),
                if (results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 22),
                    child: Text(
                      'No catalog match found. Try a different search, use Nouri’s estimate, or enter nutrition from the package label.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  )
                else
                  ...results.map(
                    (food) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FoodPickerTile(
                        food: food,
                        selected: food == widget.selected,
                        onTap: () => choose(food),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const InfoNote(
                  icon: Icons.straighten_rounded,
                  text:
                      'Catalog values are typical per-100-gram food composition values. Confirm the portion before logging.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
