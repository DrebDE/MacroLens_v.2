import 'package:flutter/material.dart';

import '../data/legal_content.dart';
import '../models/legal_section.dart';
import '../theme/app_colors.dart';

void showLegal(BuildContext context, LegalKind kind) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => LegalScreen(kind: kind)),
  );
}

/// Displays the Terms of Service or Privacy Policy for MacroLens.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.kind});

  final LegalKind kind;

  @override
  Widget build(BuildContext context) {
    final terms = kind == LegalKind.terms;
    final sections = terms ? termsSections : privacySections;
    return Scaffold(
      appBar: AppBar(
        title: Text(terms ? 'Terms of Service' : 'Privacy Policy'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text(
            terms ? 'MacroLens Terms of Service' : 'MacroLens Privacy Policy',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'MacroLens v2 · Updated December 2026',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          Text(
            terms
                ? 'These terms cover your use of the MacroLens nutrition-tracking app.'
                : 'This policy explains what MacroLens stores on your device, what is sent during a meal scan, and how you control your data.',
            style: const TextStyle(color: AppColors.ink, height: 1.55),
          ),
          const SizedBox(height: 14),
          ...sections.map(
            (section) => Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    section.body,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
