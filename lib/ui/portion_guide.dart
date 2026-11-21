import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'common.dart';

class _PortionCue {
  const _PortionCue({
    required this.icon,
    required this.title,
    required this.grams,
    required this.examples,
  });

  final IconData icon;
  final String title;
  final double grams;
  final String examples;
}

const _portionCues = <_PortionCue>[
  _PortionCue(
    icon: Icons.rice_bowl_outlined,
    title: 'Cupped hand / 1 cup cooked',
    grams: 150,
    examples: 'Steamed white rice, garlic rice, cooked pasta, oatmeal',
  ),
  _PortionCue(
    icon: Icons.back_hand_outlined,
    title: 'Palm of your hand',
    grams: 90,
    examples: 'Grilled chicken breast, fish fillet, steak, pork chop',
  ),
  _PortionCue(
    icon: Icons.sports_mma_outlined,
    title: 'Closed fist / 1 medium piece',
    grams: 120,
    examples: 'Medium banana, apple, baked potato, cooked vegetables',
  ),
  _PortionCue(
    icon: Icons.ramen_dining_outlined,
    title: 'Medium bowl / full serving',
    grams: 250,
    examples: 'Adobo, sinigang, soup, pancit, mixed rice bowl',
  ),
  _PortionCue(
    icon: Icons.egg_outlined,
    title: '1 large egg or small roll',
    grams: 50,
    examples: 'Boiled or fried egg, 1–2 pieces pandesal',
  ),
  _PortionCue(
    icon: Icons.spa_outlined,
    title: 'Small handful',
    grams: 30,
    examples: 'Almonds, roasted peanuts, granola, potato chips',
  ),
  _PortionCue(
    icon: Icons.thumb_up_alt_outlined,
    title: 'Thumb tip / 1 tablespoon',
    grams: 15,
    examples: 'Cooking oil, butter, peanut butter, mayo, salad dressing',
  ),
];

/// Opens an offline visual portion guide to help estimate grams without a scale.
/// When [onPickGrams] is provided, tapping any cue applies that weight directly.
Future<void> showPortionGuide(
  BuildContext context, {
  PortionUnit unit = PortionUnit.grams,
  ValueChanged<double>? onPickGrams,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (_, controller) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No-scale portion guide',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Everyday hand cues to estimate edible portions.',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close portion guide',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
              children: [
                for (final cue in _portionCues) ...[
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onPickGrams == null
                          ? null
                          : () {
                              Navigator.of(sheetContext).pop();
                              onPickGrams(cue.grams);
                            },
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: AppColors.paleGreen,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                cue.icon,
                                color: AppColors.green,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        cue.title,
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.lime,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '~${unit.formatGrams(cue.grams)} ${unit.symbol}',
                                          style: const TextStyle(
                                            color: AppColors.deepGreen,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    cue.examples,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                const InfoNote(
                  icon: Icons.info_outline_rounded,
                  text:
                      'Hand sizes and recipes vary. Tap any cue to fill it in as a starting point, then adjust to match your meal.',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Compact inline trigger button for opening [showPortionGuide].
class PortionGuideButton extends StatelessWidget {
  const PortionGuideButton({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.back_hand_outlined,
                size: 14,
                color: AppColors.green,
              ),
              SizedBox(width: 4),
              Text(
                'Portion guide',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
}

/// One-tap serving multiplier chips (½×, 1×, 1½×, 2×) built from a food's
/// reference serving weight so users without a scale can pick portions fast.
class ServingMultiplierChips extends StatelessWidget {
  const ServingMultiplierChips({
    super.key,
    required this.servingGrams,
    required this.servingLabel,
    required this.unit,
    required this.onSelectGrams,
  });

  final double servingGrams;
  final String servingLabel;
  final PortionUnit unit;
  final ValueChanged<double> onSelectGrams;

  @override
  Widget build(BuildContext context) {
    final options = <(String, double, bool)>[
      ('½× (${unit.formatGrams(servingGrams * 0.5)} ${unit.symbol})', servingGrams * 0.5, false),
      (
        servingLabel.isEmpty
            ? '1 serving (${unit.formatGrams(servingGrams)} ${unit.symbol})'
            : '$servingLabel (${unit.formatGrams(servingGrams)} ${unit.symbol})',
        servingGrams,
        true,
      ),
      ('1½× (${unit.formatGrams(servingGrams * 1.5)} ${unit.symbol})', servingGrams * 1.5, false),
      ('2× (${unit.formatGrams(servingGrams * 2)} ${unit.symbol})', servingGrams * 2, false),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final opt in options)
          if (opt.$2 >= 1 && opt.$2 <= maxPortionGrams)
            ActionChip(
              onPressed: () => onSelectGrams(opt.$2),
              label: Text(
                opt.$1,
                overflow: TextOverflow.ellipsis,
              ),
              labelStyle: TextStyle(
                color: opt.$3 ? AppColors.deepGreen : AppColors.muted,
                fontSize: 10.5,
                fontWeight: opt.$3 ? FontWeight.w700 : FontWeight.w500,
              ),
              backgroundColor: opt.$3 ? AppColors.lime : Colors.white,
              side: BorderSide(
                color: opt.$3 ? AppColors.green : AppColors.border,
              ),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
      ],
    );
  }
}
