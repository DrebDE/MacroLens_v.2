import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Selected meal photo preview with Nouri's live animated scan-beam overlay.
class PhotoPreviewCard extends StatelessWidget {
  const PhotoPreviewCard({
    super.key,
    required this.bytes,
    this.scanning = false,
  });

  final Uint8List? bytes;
  final bool scanning;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: 238,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFEEF5ED),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scanning ? AppColors.green : AppColors.border,
            width: scanning ? 1.8 : 1,
          ),
        ),
        child: bytes == null
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.camera_alt_rounded,
                        size: 44,
                        color: AppColors.green,
                      ),
                      SizedBox(height: 9),
                      Text(
                        'Take a photo or upload food',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'One food or one mixed dish per scan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(bytes!, fit: BoxFit.cover),
                  if (scanning) const ScanBeamOverlay(),
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (scanning ? AppColors.deepGreen : Colors.black)
                            .withValues(alpha: .68),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        scanning ? 'Nouri scanning' : 'Selected photo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
}

/// Sweeping green scan-line overlay displayed while Nouri analyzes a photo.
class ScanBeamOverlay extends StatefulWidget {
  const ScanBeamOverlay({super.key});

  @override
  State<ScanBeamOverlay> createState() => _ScanBeamOverlayState();
}

class _ScanBeamOverlayState extends State<ScanBeamOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: AppColors.deepGreen.withValues(alpha: 0.16)),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final y = 12 + _controller.value * (constraints.maxHeight - 24);
                  return Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: (y - 24).clamp(0.0, constraints.maxHeight),
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.green.withValues(alpha: 0.0),
                                AppColors.lime.withValues(alpha: 0.45),
                                AppColors.green.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        top: y,
                        height: 2.5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.green.withValues(alpha: 0.85),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.deepGreen.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.lime,
                          size: 13,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Estimating food and portion…',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
