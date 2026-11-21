# MacroLens Privacy Policy

**MacroLens v2 — Prototype notice (updated November 2026)**

This notice describes what the MacroLens v2 app stores locally, what leaves the device when you scan food with Nouri, and what deletion controls are available. The in-app Privacy Policy mirrors this document.

## Local demo login

- Sign-in and registration are device-local demonstration flows. No remote account server or cloud profile database is connected.
- Email and password inputs are validated on your device only. Passwords are cleared after validation and are never transmitted or saved.
- A device-only sign-in flag keeps your session active across restarts until you sign out.
- The forgot-password screen explains that no reset email can be sent because no account service exists.

## Data saved on your device

The app stores the following in private local app storage (`SharedPreferences`):

- the local demo sign-in flag;
- your profile details (name, age, height, current weight, weight check-in history, activity level, goal, optional goal weight, and calorie-estimate setting);
- your custom foods (created from package labels or manual entry);
- your meal history (food name, per-100-g values, portion grams, meal category, and date/time).

Android cloud backup is disabled (`android:allowBackup="false"`). Profile measurements, credentials, custom foods, and meal history are never included in a scan request.

## Food photos and hosted scanning (Nouri)

Nothing leaves your phone unless you select a photo and tap **Scan with Nouri**:

1. The app checks the image signature and resizes large photos before upload.
2. The app sends **only** the selected photo over HTTPS (`POST /api/analyze`, multipart field `image`) to the hosted MacroLens scanner service (plus the build's `x-scanner-token` header when configured).
3. The hosted scanner validates and resizes the photo in memory, forwards the image and food-analysis prompt to the configured vision provider (**DeepSeek `deepseek-flash`** by default), validates the structured response, and returns the result with `Cache-Control: no-store`.
4. The app displays the estimate for your review. No meal is logged until you tap **Log food**.

MacroLens does not save scanner photos to your gallery or meal log, and the hosted scanner does not intentionally persist uploaded photos to disk or log image bytes, API keys, or access tokens. Your device's image picker may retain a temporary cached copy until Android clears it.

## Third-party processing

- **Render** hosts the FastAPI scanner backend and processes standard request metadata (such as IP address and timestamps) under Render's terms.
- **DeepSeek** (the default vision provider) receives the submitted food photo and prompt. DeepSeek's privacy policy states that it collects user inputs, may use them to improve and train its technology, retains data as necessary for its services and legal obligations, and may process data outside your country. Do not scan sensitive, personal, or confidential images. See:
  - [DeepSeek Privacy Policy](https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html)
  - [DeepSeek Open Platform Terms of Service](https://cdn.deepseek.com/policies/en-US/deepseek-open-platform-terms-of-service.html)
  - [DeepSeek API Documentation](https://api-docs.deepseek.com/)

## Deletion controls

- **Undo**: immediately removes a newly logged entry within the 3-second notice.
- **Edit / Remove**: edit or delete any individual meal entry from Today or Food log.
- **Clear meal history**: deletes every locally saved meal entry from Profile.
- **Sign out**: ends the local session while keeping local records on the device.
- **Clear app data / Uninstall**: removes the sign-in flag, profile, custom foods, and meal history from your device.

## Offline use & teens

- Saved meal logs, catalog search, and manual/custom food entry work fully offline.
- MacroLens is intended for ages 13+. Calculated daily calorie and macro goals are hidden for users under 18, while food logging remains available.
