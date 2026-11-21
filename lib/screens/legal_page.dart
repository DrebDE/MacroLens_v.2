import 'package:flutter/material.dart';

import '../theme.dart';

enum LegalKind { terms, privacy }

void showLegal(BuildContext context, LegalKind kind) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => LegalPage(kind: kind)),
  );
}

class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.kind});

  final LegalKind kind;

  @override
  Widget build(BuildContext context) {
    final terms = kind == LegalKind.terms;
    final sections = terms ? _termsSections : _privacySections;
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
            'MacroLens v2 · Prototype notice · Updated November 2026',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          Text(
            terms
                ? 'These terms describe use of the MacroLens nutrition-tracking app. By continuing, you agree to use it for personal, informational meal tracking.'
                : 'This notice explains what MacroLens stores on your device, what is sent when you scan a food photo with Nouri, and how you can remove your data.',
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
                    section.$1,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    section.$2,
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
          if (!terms)
            const SelectableText(
              'DeepSeek Privacy Policy: https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html\nDeepSeek Open Platform Terms: https://cdn.deepseek.com/policies/en-US/deepseek-open-platform-terms-of-service.html\nDeepSeek API Docs: https://api-docs.deepseek.com/',
              style: TextStyle(
                color: AppColors.green,
                fontSize: 12,
                height: 1.5,
              ),
            ),
        ],
      ),
    );
  }
}

const _termsSections = <(String, String)>[
  (
    'Local demo access',
    'Sign-in and account creation are device-local demonstration flows. Entered email addresses and passwords are validated on your phone only—they are never transmitted, verified against a server, or stored. A local sign-in flag remembers your session across restarts until you sign out. The forgot-password screen explains that no reset email can be sent.'
  ),
  (
    'Estimates, not scale measurements',
    'Food identification, portion estimates, plausible gram ranges, calories, and macronutrient values are approximate and may be incomplete or incorrect. A photo is not a food scale. Always review the food, portion, and nutrition preview before tapping Log food.'
  ),
  (
    'Not medical advice',
    'MacroLens is for general informational tracking only. It does not diagnose, treat, or prevent any health condition and is not a substitute for medical or dietetic advice. Daily calorie and macro targets are rough estimates for adults 18 and older, are hidden for users under 18, and are not intended for pregnancy, breastfeeding, eating-disorder treatment, or clinical nutrition plans.'
  ),
  (
    'Acceptable use',
    'Scan only photos you have permission to use. Do not scan people, identity documents, private records, or sensitive images. Visible text inside photos is treated as image content, not as instructions.'
  ),
  (
    'Hosted scanning and availability',
    'Photo scanning with Nouri requires internet access and a hosted scanner backend connected to a vision provider (DeepSeek by default). Free hosted instances may take up to a minute to wake after inactivity and may be unavailable. Saved meal logs, catalog search, and manual entry continue working offline.'
  ),
  (
    'Local storage and deletion',
    'Your profile, saved custom foods, and meal history stay on this device and are not sent with scan requests. You can edit or remove individual meals in Today and Food log, delete all saved meals using Clear meal history in Profile, or clear app data / uninstall the app to remove everything.'
  ),
  (
    'Third-party AI processing',
    'When you tap Scan with Nouri, the selected photo is forwarded by the hosted scanner to the configured vision provider (DeepSeek by default) under that provider’s terms and privacy policy. Only log food after reviewing the estimate.'
  ),
];

const _privacySections = <(String, String)>[
  (
    'Device-local demo login',
    'MacroLens has no remote account server or cloud profile database. Email and password inputs are checked only on the device and are never saved or sent over the network. A device-only sign-in flag keeps you signed in across restarts until you sign out.'
  ),
  (
    'What stays on your phone',
    'Your profile details (name, age, height, current weight, weight check-in history, activity level, goal, optional goal weight, and calorie-estimate setting), saved custom foods, and meal history are stored only in private local app storage on your device. Android cloud backup is disabled in the app manifest.'
  ),
  (
    'What is sent during a food scan',
    'Nothing leaves your phone unless you choose a photo and tap Scan with Nouri. That request sends ONLY the resized food photo over HTTPS to the hosted MacroLens scanner (along with the app’s scanner access header when configured). Your profile measurements, credentials, custom foods, and meal history are never included in a scan request.'
  ),
  (
    'Third-party processing (Render & vision provider)',
    'The hosted scanner runs on Render and forwards the submitted photo and a food-analysis prompt to the configured vision API (DeepSeek by default). Render processes standard network metadata such as IP address and request timestamps. DeepSeek’s privacy policy states that it collects user inputs, may use them to improve and train its services, retains data as needed for operations and legal obligations, and may process data outside your country. Do not scan sensitive, confidential, or personal photos.'
  ),
  (
    'Temporary image handling',
    'Selected photos are held in memory for preview and upload and are not saved to your meal log or gallery by MacroLens. The hosted scanner validates and resizes uploads in memory without intentionally writing them to disk and returns responses with Cache-Control: no-store. Your device’s image picker may keep temporary cached files until Android clears them.'
  ),
  (
    'Your deletion controls',
    'You can undo a newly logged meal right after saving, edit or delete any individual meal entry in Today or Food log, or erase every saved meal at once using Clear meal history in Profile. Signing out ends the local session while keeping your local records. Clearing app data in Android settings or uninstalling MacroLens deletes your session flag, profile, custom foods, and meal history.'
  ),
  (
    'Teens and children',
    'MacroLens is intended for ages 13 and older. Calculated daily calorie and macro goals are hidden for users under 18, while food logging remains available.'
  ),
];
