import 'package:flutter/material.dart';

import '../models/health_profile.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';
import '../widgets/portion_fields.dart';
import '../widgets/section_card.dart';

/// First-use onboarding and subsequent editing form for [HealthProfile].
class ProfileEditorScreen extends StatefulWidget {
  const ProfileEditorScreen({
    super.key,
    required this.profile,
    required this.onSave,
    this.isSetup = false,
  });

  final HealthProfile profile;
  final Future<void> Function(HealthProfile updated) onSave;
  final bool isSetup;

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.profile.name);
  late final age = TextEditingController(
    text: widget.profile.age == 0 ? '' : '${widget.profile.age}',
  );
  late final height = TextEditingController(
    text: widget.profile.height == 0 ? '' : '${widget.profile.height}',
  );
  late final weight = TextEditingController(
    text: widget.profile.weight == 0 ? '' : '${widget.profile.weight}',
  );
  late final goalWeight = TextEditingController(
    text: widget.profile.goalWeight?.toString() ?? '',
  );
  late String formulaSetting = widget.profile.formulaSetting;
  late String goal = widget.profile.goal;
  late double activity = widget.profile.activity;
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    age.dispose();
    height.dispose();
    weight.dispose();
    goalWeight.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving || !(formKey.currentState?.validate() ?? false)) return;
    final ageValue = int.parse(age.text.trim());
    final heightValue = parseNumericInput(height.text)!;
    final weightValue = parseNumericInput(weight.text)!;
    final targetValue =
        goal == 'Maintain weight' || goalWeight.text.trim().isEmpty
            ? null
            : parseNumericInput(goalWeight.text);

    final updated = widget.profile.clone()
      ..name = name.text.trim()
      ..age = ageValue
      ..height = heightValue
      ..goal = goal
      ..goalWeight = targetValue
      ..formulaSetting = formulaSetting
      ..activity = activity;
    if (updated.weightHistory.isEmpty ||
        (updated.weight - weightValue).abs() >= 0.05) {
      updated.recordWeight(weightValue);
    } else {
      updated.weight = weightValue;
    }

    setState(() => saving = true);
    try {
      await widget.onSave(updated);
      if (!mounted) return;
      if (!widget.isSetup) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your profile. Please try again.'),
        ),
      );
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.isSetup,
          title: Text(widget.isSetup ? 'Set up your profile' : 'Edit profile'),
        ),
        body: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
            children: [
              Text(
                widget.isSetup
                    ? 'A few details help MacroLens estimate your daily targets. Everything here stays on your device.'
                    : 'Update your details and nutrition goal. Everything here stays on your device.',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  counterText: '',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return 'Enter your name.';
                  if (text.length > 60) return 'Use 60 characters or fewer.';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: age,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Age (years)',
                  prefixIcon: Icon(Icons.cake_outlined),
                ),
                validator: (value) {
                  final parsed = int.tryParse((value ?? '').trim());
                  if (parsed == null || parsed < 13 || parsed > 110) {
                    return 'Enter an age from 13 to 110.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                minSideBySideWidth: 290,
                first: TextFormField(
                  controller: height,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Height',
                    suffixText: 'cm',
                  ),
                  validator: (value) {
                    final parsed = parseNumericInput(value ?? '');
                    if (parsed == null || parsed < 100 || parsed > 250) {
                      return 'Use 100–250 cm.';
                    }
                    return null;
                  },
                ),
                second: TextFormField(
                  controller: weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Current weight',
                    suffixText: 'kg',
                  ),
                  validator: (value) {
                    final parsed = parseNumericInput(value ?? '');
                    if (parsed == null || parsed < 30 || parsed > 350) {
                      return 'Use 30–350 kg.';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: goal,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Your goal',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
                items: HealthProfile.goals
                    .map(
                      (value) => DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => goal = value ?? goal),
              ),
              if (goal != 'Maintain weight') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: goalWeight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Goal weight (optional)',
                    suffixText: 'kg',
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.isEmpty) return null;
                    final parsed = parseNumericInput(text);
                    final current = parseNumericInput(weight.text);
                    if (parsed == null || parsed < 30 || parsed > 350) {
                      return 'Use 30–350 kg.';
                    }
                    if (current != null &&
                        ((goal == 'Lose weight' && parsed >= current) ||
                            (goal == 'Gain weight' && parsed <= current))) {
                      return goal == 'Lose weight'
                          ? 'For this goal, enter a lower weight.'
                          : 'For this goal, enter a higher weight.';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<double>(
                initialValue: activity,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Usual activity level',
                  prefixIcon: Icon(Icons.directions_walk_outlined),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 1.2,
                    child: Text('Mostly sitting'),
                  ),
                  DropdownMenuItem(
                    value: 1.375,
                    child: Text('Light activity'),
                  ),
                  DropdownMenuItem(
                    value: 1.55,
                    child: Text('Moderate activity'),
                  ),
                  DropdownMenuItem(
                    value: 1.725,
                    child: Text('Very active'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => activity = value ?? activity),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: formulaSetting,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sex used for estimate',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                items: HealthProfile.formulaSettings
                    .map(
                      (value) => DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => formulaSetting = value ?? formulaSetting),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 5, left: 12, right: 12),
                child: Text(
                  'Used only to estimate your daily calorie goal. Choose “Average” if you prefer not to use a sex-specific estimate.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 15),
              const InfoNote(
                icon: Icons.medical_information_outlined,
                text:
                    'Daily goals are rough estimates for adults 18 and older. They are not intended for pregnancy, breastfeeding, eating-disorder treatment, or medical nutrition plans. Goals are not estimated for users under 18.',
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: saving ? null : submit,
              child: saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(widget.isSetup ? 'Save profile' : 'Save changes'),
            ),
          ),
        ),
      );
}
