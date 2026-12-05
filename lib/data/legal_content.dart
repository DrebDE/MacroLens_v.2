import '../models/legal_section.dart';

const termsSections = <LegalSection>[
  LegalSection(
    title: 'Local demo access',
    body:
        'Sign-in and account creation are device-local demonstration flows. Entered email addresses and passwords are validated on your phone only—they are never transmitted, verified against a server, or stored. A local sign-in flag remembers your session across restarts until you sign out. The forgot-password screen explains that no reset email can be sent.',
  ),
  LegalSection(
    title: 'Estimates, not scale measurements',
    body:
        'Food identification, portion estimates, plausible gram ranges, calories, and macronutrient values are approximate and may be incomplete or incorrect. A photo is not a food scale. Always review the food, portion, and nutrition preview before tapping Log food.',
  ),
  LegalSection(
    title: 'Not medical advice',
    body:
        'MacroLens is for general informational tracking only. It does not diagnose, treat, or prevent any health condition and is not a substitute for medical or dietetic advice. Daily calorie and macro targets are rough estimates for adults 18 and older, are hidden for users under 18, and are not intended for pregnancy, breastfeeding, eating-disorder treatment, or clinical nutrition plans.',
  ),
  LegalSection(
    title: 'Acceptable use',
    body:
        'Scan only photos you have permission to use. Do not scan people, identity documents, private records, or sensitive images. Visible text inside photos is treated as image content, not as instructions.',
  ),
  LegalSection(
    title: 'Hosted scanning and availability',
    body:
        'Photo scanning with Nouri requires internet access and a hosted scanner backend connected to a vision provider (DeepSeek by default). Free hosted instances may take up to a minute to wake after inactivity and may be unavailable. Saved meal logs, catalog search, and manual entry continue working offline.',
  ),
  LegalSection(
    title: 'Local storage and deletion',
    body:
        'Your profile, saved custom foods, and meal history stay on this device and are not sent with scan requests. You can edit or remove individual meals in Today and Food log, delete all saved meals using Clear meal history in Profile, or clear app data / uninstall the app to remove everything.',
  ),
  LegalSection(
    title: 'Third-party AI processing',
    body:
        'When you tap Scan with Nouri, the selected photo is forwarded by the hosted scanner to the configured vision provider (DeepSeek by default) under that provider’s terms and privacy policy. Only log food after reviewing the estimate.',
  ),
];

const privacySections = <LegalSection>[
  LegalSection(
    title: 'Device-local demo login',
    body:
        'MacroLens has no remote account server or cloud profile database. Email and password inputs are checked only on the device and are never saved or sent over the network. A device-only sign-in flag keeps you signed in across restarts until you sign out.',
  ),
  LegalSection(
    title: 'What stays on your phone',
    body:
        'Your profile details (name, age, height, current weight, weight check-in history, activity level, goal, optional goal weight, and calorie-estimate setting), saved custom foods, and meal history are stored only in private local app storage on your device. Android cloud backup is disabled in the app manifest.',
  ),
  LegalSection(
    title: 'What is sent during a food scan',
    body:
        'Nothing leaves your phone unless you choose a photo and tap Scan with Nouri. That request sends ONLY the resized food photo over HTTPS to the hosted MacroLens scanner (along with the app’s scanner access header when configured). Your profile measurements, credentials, custom foods, and meal history are never included in a scan request.',
  ),
  LegalSection(
    title: 'Third-party processing (Render & vision provider)',
    body:
        'The hosted scanner runs on Render and forwards the submitted photo and a food-analysis prompt to the configured vision API (DeepSeek by default). Render processes standard network metadata such as IP address and request timestamps. DeepSeek’s privacy policy states that it collects user inputs, may use them to improve and train its services, retains data as needed for operations and legal obligations, and may process data outside your country. Do not scan sensitive, confidential, or personal photos.',
  ),
  LegalSection(
    title: 'Temporary image handling',
    body:
        'Selected photos are held in memory for preview and upload and are not saved to your meal log or gallery by MacroLens. The hosted scanner validates and resizes uploads in memory without intentionally writing them to disk and returns responses with Cache-Control: no-store. Your device’s image picker may keep temporary cached files until Android clears them.',
  ),
  LegalSection(
    title: 'Your deletion controls',
    body:
        'You can undo a newly logged meal right after saving, edit or delete any individual meal entry in Today or Food log, or erase every saved meal at once using Clear meal history in Profile. Signing out ends the local session while keeping your local records. Clearing app data in Android settings or uninstalling MacroLens deletes your session flag, profile, custom foods, and meal history.',
  ),
  LegalSection(
    title: 'Teens and children',
    body:
        'MacroLens is intended for ages 13 and older. Calculated daily calorie and macro goals are hidden for users under 18, while food logging remains available.',
  ),
];

const deepSeekPolicyLinks =
    'DeepSeek Privacy Policy: https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html\n'
    'DeepSeek Open Platform Terms: https://cdn.deepseek.com/policies/en-US/deepseek-open-platform-terms-of-service.html\n'
    'DeepSeek API Docs: https://api-docs.deepseek.com/';
