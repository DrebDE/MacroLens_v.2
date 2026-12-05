import 'package:flutter/material.dart';

import '../models/health_profile.dart';
import '../models/legal_section.dart';
import '../theme/app_colors.dart';
import '../utils/format_utils.dart';
import '../widgets/app_brand.dart';
import '../widgets/profile_widgets.dart';
import '../widgets/section_card.dart';
import '../widgets/weight_check_in_card.dart';
import '../widgets/weight_update_dialog.dart';
import 'legal_screen.dart';
import 'profile_editor_screen.dart';

/// User profile overview, adult daily targets, weight check-in history, and data controls.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onSaved,
    required this.onSignOut,
    required this.onClearHistory,
    required this.hasHistory,
  });

  final HealthProfile profile;
  final Future<void> Function(HealthProfile updated) onSaved;
  final VoidCallback onSignOut;
  final Future<void> Function() onClearHistory;
  final bool hasHistory;

  Future<void> _edit(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProfileEditorScreen(
          profile: profile,
          onSave: onSaved,
        ),
      ),
    );
  }

  Future<void> _updateWeight(BuildContext context) async {
    final newKg = await showDialog<double>(
      context: context,
      builder: (_) => WeightUpdateDialog(initialWeight: profile.weight),
    );
    if (newKg == null || !context.mounted) return;
    final updated = profile.clone()..recordWeight(newKg);
    try {
      await onSaved(updated);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Weight updated'),
            duration: Duration(seconds: 3),
            persist: false,
            dismissDirection: DismissDirection.horizontal,
          ),
        );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save your weight. Please try again.'),
          ),
        );
    }
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear meal history?'),
        content: const Text(
          'This deletes every meal entry saved on this device. Your profile and demo sign-in stay. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete history'),
          ),
        ],
      ),
    );
    if (confirmed == true) await onClearHistory();
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out of this device?'),
        content: const Text(
          'Your profile and meal history stay on this device. You will return to the local demo sign-in screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final initial = profile.name.trim().isEmpty
        ? '?'
        : profile.name.trim()[0].toUpperCase();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
      children: [
        const AppBrand(),
        const SizedBox(height: 16),
        const Text(
          'Profile & goals',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Your details and daily nutrition targets.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 13),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppColors.deepGreen,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name.trim().isEmpty
                              ? 'Your profile'
                              : profile.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            ProfilePill(text: profile.goal),
                            if (profile.goalWeight != null)
                              ProfilePill(
                                text:
                                    'Goal ${profile.goalWeight!.toStringAsFixed(1)} kg',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _edit(context),
                    tooltip: 'Edit profile',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: AppColors.green,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              ProfileInfoRow(
                icon: Icons.cake_outlined,
                label: 'Age',
                value: profile.age == 0 ? 'Not set' : '${profile.age} years',
              ),
              ProfileInfoRow(
                icon: Icons.height_rounded,
                label: 'Height',
                value: profile.height == 0
                    ? 'Not set'
                    : '${profile.height.toStringAsFixed(0)} cm',
              ),
              ProfileInfoRow(
                icon: Icons.monitor_weight_outlined,
                label: 'Current weight',
                value: profile.weight == 0
                    ? 'Not set'
                    : '${profile.weight.toStringAsFixed(1)} kg',
              ),
              ProfileInfoRow(
                icon: Icons.directions_walk_outlined,
                label: 'Activity',
                value: profile.activityLabel,
              ),
              ProfileInfoRow(
                icon: Icons.tune_rounded,
                label: 'Sex used for estimate',
                value: profile.formulaSetting,
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit profile'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        if (profile.canEstimateCalories) ...[
          SectionCard(
            color: AppColors.deepGreen,
            borderColor: AppColors.deepGreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DAILY CALORIE GOAL',
                  style: TextStyle(
                    color: AppColors.lime,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatWhole(profile.calories),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 5, bottom: 3),
                      child: Text(
                        'kcal / day',
                        style: TextStyle(
                          color: AppColors.lime,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${profile.goal} · ${profile.activityLabel}',
                  style: const TextStyle(
                    color: AppColors.lime,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: DarkMacroTile(
                        label: 'Protein',
                        grams: profile.proteinGoal,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DarkMacroTile(
                        label: 'Carbs',
                        grams: profile.carbsGoal,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DarkMacroTile(
                        label: 'Fat',
                        grams: profile.fatGoal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'A rough daily goal based on your profile. Update your details whenever things change.',
                  style: TextStyle(
                    color: AppColors.lime,
                    fontSize: 10,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.paleGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.eco_outlined,
                        color: AppColors.green,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Daily goals aren’t available',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'We don’t set calorie or macro goals for users under 18. You can still track what you eat and review your totals in Today and Food log.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        WeightCheckInCard(
          profile: profile,
          onUpdateWeight: () => _updateWeight(context),
        ),
        const SizedBox(height: 12),
        const InfoNote(
          icon: Icons.medical_information_outlined,
          text:
              'Daily goals are rough estimates for adults, not medical advice. They are not intended for pregnancy, breastfeeding, eating-disorder treatment, or medical nutrition plans. Talk to a qualified professional for personal goals.',
        ),
        const SizedBox(height: 16),
        const SectionHeading(title: 'About MacroLens'),
        const SizedBox(height: 8),
        SectionCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.description_outlined,
                  color: AppColors.green,
                ),
                title: const Text('Terms of Service'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                ),
                onTap: () => showLegal(context, LegalKind.terms),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(
                  Icons.privacy_tip_outlined,
                  color: AppColors.green,
                ),
                title: const Text('Privacy Policy'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                ),
                onTap: () => showLegal(context, LegalKind.privacy),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeading(title: 'Your data'),
        const SizedBox(height: 8),
        SectionCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(
              Icons.delete_sweep_outlined,
              color: AppColors.green,
            ),
            title: const Text('Clear meal history'),
            subtitle: Text(
              hasHistory
                  ? 'Delete every locally saved meal entry'
                  : 'No meal history saved',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.muted,
            ),
            enabled: hasHistory,
            onTap: hasHistory ? () => _confirmClear(context) : null,
          ),
        ),
        const SizedBox(height: 13),
        OutlinedButton.icon(
          onPressed: () => _confirmSignOut(context),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text('Sign out of this device'),
        ),
        const SizedBox(height: 12),
        const Text(
          'Profile details and meal history are stored on this device only. A scan sends only the selected photo to Nouri’s hosted scanner.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 10.5,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
