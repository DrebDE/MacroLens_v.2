import '../models/legal_section.dart';

const termsSections = <LegalSection>[
  LegalSection(
    title: 'Account & local access',
    body:
        'MacroLens stores your profile, custom foods, and meal logs directly on your device. Sign-in credentials are verified locally and are never sent to a remote account server.',
  ),
  LegalSection(
    title: 'Nutrition & portion reference',
    body:
        'Scanned food nutrition is cross-referenced against standard food composition tables and visual portion calibration. You can review or fine-tune any food or gram amount before saving it to your log.',
  ),
  LegalSection(
    title: 'General wellness use',
    body:
        'MacroLens is designed for everyday personal nutrition tracking and is not a substitute for professional medical or clinical dietary care. Daily calorie and macro targets are calculated for adults 18 and older and are hidden for younger users.',
  ),
  LegalSection(
    title: 'Photo scanning',
    body:
        'Scan only food and drink photos you have permission to use. Photo scanning requires an internet connection, while meal logging, database search, and manual entry work fully offline.',
  ),
  LegalSection(
    title: 'Your data controls',
    body:
        'You can edit or remove individual meals in Today and Food log, clear all saved meals in Profile, or remove all local data by clearing app storage or uninstalling MacroLens.',
  ),
];

const privacySections = <LegalSection>[
  LegalSection(
    title: 'Stored on your device',
    body:
        'Your profile details (name, age, height, weight, weight check-in history, activity level, and goals), custom foods, and meal history are saved privately on your device only. Cloud backup is disabled in the app manifest.',
  ),
  LegalSection(
    title: 'When you scan a meal',
    body:
        'Nothing leaves your phone unless you select a photo and start a meal scan. Only the selected meal photo is uploaded over HTTPS for food identification and portion calculation. Your profile, credentials, custom foods, and meal history are never sent.',
  ),
  LegalSection(
    title: 'Image handling',
    body:
        'Selected photos are processed in memory for preview and analysis and are not saved to your meal log or written to disk by the scanner service. Responses are returned with Cache-Control: no-store.',
  ),
  LegalSection(
    title: 'Deleting your data',
    body:
        'You can undo a newly logged meal right after saving, edit or delete any individual meal entry, or erase all saved meals from Profile. Clearing app data in Android settings or uninstalling MacroLens removes all local records.',
  ),
  LegalSection(
    title: 'Users under 18',
    body:
        'MacroLens is intended for ages 13 and older. Daily calorie and macro targets are hidden for users under 18 while meal logging remains available.',
  ),
];
