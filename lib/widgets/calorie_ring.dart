import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Animated circular calorie-goal ring that respects reduced-motion settings.
class CalorieRing extends StatelessWidget {
  const CalorieRing({
    super.key,
    required this.consumed,
    required this.goal,
    this.size = 72,
  });

  final double consumed;
  final double goal;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ratio =
        goal <= 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0).toDouble();
    final percent = goal <= 0 ? 0.0 : (consumed / goal * 100);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reducedMotion ? Duration.zero : const Duration(milliseconds: 420);
    return Semantics(
      label: goal <= 0
          ? 'No daily calorie target'
          : '${percent.round()} percent of daily calorie target',
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: ratio),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, animatedRatio, _) => Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: size,
                child: CircularProgressIndicator(
                  value: animatedRatio,
                  strokeWidth: 7,
                  backgroundColor: AppColors.lime,
                  color: AppColors.green,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: percent),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedPercent, _) => Text(
                      '${animatedPercent.round()}%',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
