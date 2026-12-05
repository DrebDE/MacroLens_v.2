import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/health_profile.dart';
import '../models/weight_check_in.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import 'profile_widgets.dart';
import 'section_card.dart';

/// Displays monthly weight check-in status, sparkline trend, and recent entries.
class WeightCheckInCard extends StatelessWidget {
  const WeightCheckInCard({
    super.key,
    required this.profile,
    required this.onUpdateWeight,
  });

  final HealthProfile profile;
  final VoidCallback onUpdateWeight;

  @override
  Widget build(BuildContext context) {
    final history = profile.weightHistory;
    final lastDate = profile.lastWeightCheckIn;
    final due = profile.weightCheckInDue();
    final statusText = lastDate == null
        ? 'Check in monthly to keep your targets current.'
        : due
            ? 'Last updated ${dateLong(lastDate)} · Monthly check-in due'
            : isToday(lastDate)
                ? 'Last updated today'
                : 'Last updated ${dateLong(lastDate)}';
    final delta =
        history.length >= 2 ? history.last.kg - history.first.kg : null;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Weight check-in',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (due) const ProfilePill(text: 'Check-in due'),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            statusText,
            style: TextStyle(
              color: due ? AppColors.green : AppColors.muted,
              fontSize: 10.5,
              fontWeight: due ? FontWeight.w700 : FontWeight.w400,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    profile.weight == 0
                        ? '—'
                        : profile.weight.toStringAsFixed(1),
                    style: const TextStyle(
                      color: AppColors.deepGreen,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 2),
                    child: Text(
                      'kg',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (delta != null)
                ProfilePill(
                  text:
                      '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                ),
            ],
          ),
          if (history.length >= 2) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: CustomPaint(
                painter: WeightSparklinePainter(history),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 6),
            for (final checkIn in history.reversed.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        friendlyDayLabel(checkIn.date),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${checkIn.kg.toStringAsFixed(1)} kg',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onUpdateWeight,
              icon: const Icon(Icons.monitor_weight_outlined, size: 17),
              label: const Text('Update weight'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom sparkline trend chart for local weight check-in history.
class WeightSparklinePainter extends CustomPainter {
  const WeightSparklinePainter(this.points);

  final List<WeightCheckIn> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width <= 0 || size.height <= 0) return;
    final weights = points.map((p) => p.kg).toList();
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final span = math.max(0.5, maxW - minW);

    const padX = 8.0;
    const padY = 8.0;
    final usableW = math.max(1.0, size.width - padX * 2);
    final usableH = math.max(1.0, size.height - padY * 2);

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = padX + (i / (points.length - 1)) * usableW;
      final norm = (points[i].kg - minW) / span;
      final y = size.height - padY - norm * usableH;
      coords.add(Offset(x, y));
    }

    final fillPath = Path()..moveTo(coords.first.dx, size.height - padY);
    for (final c in coords) {
      fillPath.lineTo(c.dx, c.dy);
    }
    fillPath
      ..lineTo(coords.last.dx, size.height - padY)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.green.withValues(alpha: 0.22),
          AppColors.green.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      linePath.lineTo(coords[i].dx, coords[i].dy);
    }
    final linePaint = Paint()
      ..color = AppColors.green
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    final dotPaint = Paint()..color = AppColors.deepGreen;
    final ringPaint = Paint()..color = Colors.white;
    for (final c in coords) {
      canvas.drawCircle(c, 4.2, ringPaint);
      canvas.drawCircle(c, 2.8, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant WeightSparklinePainter oldDelegate) =>
      oldDelegate.points != points;
}
