import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'macrolens_logo.dart';

/// Top brand header bar displaying the MacroLens emblem and title.
class AppBrand extends StatelessWidget {
  const AppBrand({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const MacroLensLogo(size: 38, borderRadius: 11),
          const SizedBox(width: 9),
          const Expanded(
            child: Text(
              'MacroLens',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}
