import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Displays the custom MacroLens brand emblem exported from Canva.
class MacroLensLogo extends StatelessWidget {
  const MacroLensLogo({
    super.key,
    this.size = 40,
    this.borderRadius = 12,
    this.showShadow = false,
  });

  static const String iconAsset = 'assets/images/macrolens_icon.png';
  static const String stackedLogoAsset = 'assets/images/macrolens_logo.png';

  final double size;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: radius,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          iconAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'MacroLens logo',
          errorBuilder: (_, __, ___) => Center(
            child: Icon(
              Icons.center_focus_strong_rounded,
              color: Colors.white,
              size: size * 0.56,
            ),
          ),
        ),
      ),
    );
  }
}
