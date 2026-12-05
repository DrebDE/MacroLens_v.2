import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Segmented Sign-in / Create-account switcher on the auth screen.
class AuthTabs extends StatelessWidget {
  const AuthTabs({super.key, required this.register, required this.onChanged});

  final bool register;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.paleGreen,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: _AuthTab(
                label: 'Sign in',
                selected: !register,
                onTap: () => onChanged(false),
              ),
            ),
            Expanded(
              child: _AuthTab(
                label: 'Create account',
                selected: register,
                onTap: () => onChanged(true),
              ),
            ),
          ],
        ),
      );
}

class _AuthTab extends StatelessWidget {
  const _AuthTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: selected ? Border.all(color: AppColors.border) : null,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppColors.ink : AppColors.muted,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
}

/// Terms & Privacy checkbox copy shown during account creation.
class AgreementText extends StatelessWidget {
  const AgreementText({
    super.key,
    required this.onTerms,
    required this.onPrivacy,
  });

  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'I agree to the ',
            style: TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          _LegalLink(label: 'Terms of Service', onTap: onTerms),
          const Text(
            ' and ',
            style: TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          _LegalLink(label: 'Privacy Policy', onTap: onPrivacy),
          const Text(
            '.',
            style: TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
        ],
      );
}

/// Compact Terms & Privacy footer shown beneath the Sign-in button.
class LegalFooter extends StatelessWidget {
  const LegalFooter({
    super.key,
    required this.onTerms,
    required this.onPrivacy,
  });

  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'By continuing, you agree to our ',
            style: TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
          _LegalLink(label: 'Terms', onTap: onTerms),
          const Text(
            ' and ',
            style: TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
          _LegalLink(label: 'Privacy Policy', onTap: onPrivacy),
          const Text(
            '.',
            style: TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      );
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.green,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
          ),
        ),
      );
}
