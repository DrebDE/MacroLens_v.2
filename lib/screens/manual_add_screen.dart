import 'package:flutter/material.dart';

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../widgets/manual_entry_form.dart';

/// Full-screen wrapper around [ManualEntryForm] for direct standalone usage.
class ManualAddScreen extends StatefulWidget {
  const ManualAddScreen({
    super.key,
    required this.day,
    this.initialMeal = 'Snack',
    this.initialFood,
    this.initialMode = ManualEntryMode.catalog,
    this.catalog,
    this.customFoods = const [],
    this.recentFoods = const [],
    this.onSaveCustomFood,
  });

  final DateTime day;
  final String initialMeal;
  final Food? initialFood;
  final ManualEntryMode initialMode;
  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final List<Food> recentFoods;
  final ValueChanged<Food>? onSaveCustomFood;

  @override
  State<ManualAddScreen> createState() => _ManualAddScreenState();
}

class _ManualAddScreenState extends State<ManualAddScreen> {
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
            recentFoods: widget.recentFoods,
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
