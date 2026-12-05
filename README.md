# MacroLens v2

MacroLens is a Flutter Android app for tracking food portions, calories, protein, carbohydrates, and fat when you don't have a food scale. Its food-scanning assistant is **Nouri**.

You can photograph a meal (or pick one from the gallery) for Nouri to estimate, search the bundled 240+ item offline food catalog, or enter a custom food from its package nutrition label. Once installed on an Android phone with the hosted scanner configured, scanning works over mobile data or Wi-Fi with your laptop turned off.

## Preview

| Today | Scanner | Food log | Profile |
| --- | --- | --- | --- |
| ![Today](docs/screenshots/today.png) | ![Scanner](docs/screenshots/scanner.png) | ![Food log](docs/screenshots/foodlog.png) | ![Profile](docs/screenshots/profile.png) |

## Features

- **Design & Navigation**: Dark-green primary actions, pale-green highlights, off-white backgrounds, dark readable text, and four bottom tabs in order: **Today**, **Scanner**, **Food log**, **Profile**. Portion and unit inputs stack vertically on narrow phones and enlarged text scales.
- **Sign-In & Profile**: Prototype Sign In, Create Account, Forgot Password, Terms of Service, and Privacy Policy flows with a clearly labeled device-local demo login. Inputs are validated locally, raw passwords are never stored, and the session persists across restarts. Returning users with a completed profile go straight to Today. Adult daily targets (18+) are shown in plain language without formulas or percentages; calculated targets are hidden for users under 18 while food logging remains available. Includes a device-local **Weight check-in** card with monthly reminder status and trend sparkline that recalculates daily targets immediately.
- **Today & Food Log**: Smoothly animated calorie ring, protein/carbs/fat progress bars, meals grouped by **Breakfast**, **Lunch**, **Dinner**, and **Snack**, animated weekly summary chart, month calendar marking days with entries, per-meal subtotals, edit and delete controls on every entry, and monthly summary cards.
  - **Add food** on Today or Food log opens the **Scanner** tab carrying the selected date and meal.
  - **Log food** on the Scanner screen is the final save action for both scanned food and manual input (taking a photo, accepting a suggestion, or editing a portion never saves automatically).
- **Nouri Scanner**: Camera or gallery photo → preview with live green scan-beam animation while analyzing → review estimated food, edible grams (`About 120 g`), plausible low-to-high range, offline **No-scale portion guide**, and live calories/protein/carbs/fat → adjust food/grams/ounces/meal → tap **Log food** (with double-tap protection). Handles non-food photos (e.g., keyboard only), blurry/unclear photos, packaged foods (label entry shortcut), cold starts, timeouts, and offline fallback while preserving the selected photo for retries.
- **Offline Food Library, Recent Foods & Custom Label Entry**: Bundled `assets/food_database.json` (240+ foods with USDA/typical composition values and Filipino & international dishes), a **Recently logged** shortcut strip at the top of `Choose food`, one-tap **serving multiplier chips** (`½×`, `1×`, `1½×`, `2×`), an offline **Portion guide** with everyday hand references, and offline custom-food creation from package labels ("nutrition per serving" converted automatically to the amount eaten).
- **3-Second Auto-Dismissing Confirmation + Undo**: Logging food shows **"Food logged"** with an **Undo** action that automatically disappears after 3 seconds without swiping (and supports horizontal swipe dismissal). Undo removes only the exact entry just saved and immediately updates totals.

## Flutter Project Structure (Separation of Concerns)

`lib/main.dart` is kept intentionally minimal—only launching `MaterialApp` with the app theme and `AppShellScreen`. All domain models, static data, services, utilities, screens, and reusable widgets live in dedicated folders:

```text
lib/
├── main.dart               # App entry point only (runApp + MaterialApp)
├── models/                 # One data model per file (Food, MealEntry, HealthProfile, PortionUnit, WeightCheckIn, ScanEstimate, PortionCue, LocalData, LegalSection)
├── data/                   # Static datasets & bundled catalog loader (core_foods, food_catalog, portion_cues, legal_content)
├── services/               # Persistence, config & hosted Nouri scanner API (local_store, app_config, image_preparer, scanner_response_parser, scanner_service)
├── theme/                  # Color tokens and Material 3 ThemeData (app_colors, app_theme)
├── utils/                  # Pure date, number formatting, and validation helpers (date_utils, format_utils, validators)
├── screens/                # One screen per file (app_shell, login, forgot_password, legal, today, scanner, food_log, profile, profile_editor, manual_add, edit_entry, food_picker)
└── widgets/                # Focused reusable UI components (calorie_ring, macro_progress, meal_section, week_strip, month_calendar, photo_preview_card, scan_review_card, weight_check_in_card, manual_entry_form, portion_guide_sheet, ...)
```

## Open in VS Code & Run on Your Android Phone (Windows PowerShell)

### Prerequisites

- Flutter 3.47+ with Android SDK configured
- USB data cable connected to your Android phone (e.g., Tecno) with **Settings → Developer options → USB debugging** enabled
- A deployed hosted scanner URL (see **One-Time Hosted Backend Setup on Render** below)

### 1. Clone and open in VS Code

```powershell
git clone https://github.com/DrebDE/MacroLens_v.2.git
Set-Location MacroLens_v.2
code .
```

### 2. Create your private build config (never committed)

```powershell
Copy-Item private_config.example.json private_config.json
```

Open `private_config.json` and set:

```json
{
  "MACROS_API_URL": "https://YOUR-SERVICE.onrender.com/api/analyze",
  "SCANNER_ACCESS_TOKEN": "YOUR-PRIVATE-SCANNER-ACCESS-TOKEN"
}
```

> `private_config.json` is listed in `.gitignore` and must never be committed. Never put `DEEPSEEK_API_KEY` in `private_config.json`, Dart code, or the APK.

### 3. Install Flutter packages and verify your connected phone

```powershell
flutter pub get
flutter devices
```

### 4. Run directly on your connected Android phone

```powershell
flutter run --dart-define-from-file=private_config.json
```

### 5. Build an installable APK and install it on your phone

For a standalone release APK (recommended before unplugging your phone so it runs at full speed with your laptop off):

```powershell
flutter build apk --release --dart-define-from-file=private_config.json
```

Install onto your connected Android phone via ADB:

```powershell
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
& $adb install -r "build\app\outputs\flutter-apk\app-release.apk"
```

(Or if `adb` is already on your `PATH`: `adb install -r build\app\outputs\flutter-apk\app-release.apk`.)

To build a debug APK instead:

```powershell
flutter build apk --debug --dart-define-from-file=private_config.json
& $adb install -r "build\app\outputs\flutter-apk\app-debug.apk"
```

After installation, unplug the USB cable and turn off your laptop. Open **MacroLens** on your phone using Wi-Fi or mobile data and scan immediately — no scanner code, local server, or specific Wi-Fi network is needed.

---

## One-Time Hosted Backend Setup on Render

The FastAPI backend lives in `backend/` and ships with the Render Blueprint in `render.yaml`.

### Routes preserved

- `GET /health` → `{"status":"ok"}`
- `POST /api/analyze` → multipart upload with file field named `image` and optional `x-scanner-token` header

### Deploying on Render

1. Sign in to [Render](https://dashboard.render.com/) and choose **New → Blueprint** (or **New → Web Service** pointing to `https://github.com/DrebDE/MacroLens_v.2.git` with root directory `backend`).
2. Render reads `render.yaml` and creates the `macrolens-scanner` Python web service with:
   - Build command: `pip install -r requirements.txt`
   - Start command: `uvicorn main:app --host 0.0.0.0 --port $PORT`
   - Health check path: `/health`
3. In the Render dashboard, open **Environment** for `macrolens-scanner` and set your **secrets** (only on the server, never in GitHub or the APK):
   - `DEEPSEEK_API_KEY`: your DeepSeek API key from the DeepSeek Open Platform
   - `SCANNER_ACCESS_TOKEN`: a strong private shared token matching `SCANNER_ACCESS_TOKEN` in your local `private_config.json`
4. Optional server-side configuration variables (already defaulted safely in `render.yaml`):
   - `SCANNER_PROVIDER`: `deepseek` (default; also supports OpenAI-compatible vision providers)
   - `SCANNER_MODEL`: `deepseek-flash` (verified against current official DeepSeek Vision API docs at `https://api-docs.deepseek.com/`; text-only models like `deepseek-chat` are rejected safely)
   - `SCANNER_API_URL`: `https://api.deepseek.com/chat/completions` (default)
   - `SCANNER_API_KEY`: generic override for `DEEPSEEK_API_KEY` if switching providers
   - `SCANNER_RATE_LIMIT_PER_MINUTE`: `20` (per-client sliding window)
   - `SCANNER_RATE_LIMIT_PER_HOUR`: `120`
   - `SCANNER_MAX_CONCURRENT`: `4`
5. Save and deploy. Verify health:

```powershell
Invoke-WebRequest -Uri "https://YOUR-SERVICE.onrender.com/health" -UseBasicParsing
```

Render free services sleep after ~15 minutes of inactivity; the first request after idle can take 30–60 seconds while waking up, and the app displays a wake-up notice and retry option.

### Running the backend locally (optional)

```powershell
Set-Location backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
$env:DEEPSEEK_API_KEY="your-deepseek-key"
$env:SCANNER_ACCESS_TOKEN="local-dev-token"
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

---

## Verification & Tests

Run from the repository root in Windows PowerShell:

```powershell
flutter analyze
flutter test
```

Run backend unit and mocked API tests:

```powershell
Set-Location backend
python -m unittest -v
```

## Privacy Summary

- Profile measurements, demo sign-in state, custom foods, and meal history stay on the device (`SharedPreferences`, with `android:allowBackup="false"`).
- Scan requests send **only** the resized photo (plus `x-scanner-token` when configured) over HTTPS. Profile data, credentials, and meal logs are never included in scan requests.
- See [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md) and [docs/TERMS_OF_SERVICE.md](docs/TERMS_OF_SERVICE.md).
