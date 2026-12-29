# StudyPace Android · সহজ স্টাডি রুটিন প্ল্যানার

Simple, bilingual (**Bengali + English**) Material 3 Android app for building and sharing study routines from any book's Table of Contents.

## Features
1. **Upload Table of Contents** — Pick `TXT`, `MD`, `CSV`, `JSON`, `PDF`, or a photo (`PNG`/`JPG`/`WEBP` with preview), paste text directly, or try built-in samples (`ইতিহাস`, `ভূগোল`, `পদার্থবিজ্ঞান`).
2. **Automatic Subject Detection** — Detects **History**, **Geography**, **Science**, **Math**, **CS**, **Literature**, **Polity/Economics**, or **General** from English & Bengali keywords.
3. **Hours per Day & Total Days** — Two simple sliders + light Priority selector (`High` / `Medium` / `Low`).
4. **Timeline & Native Share** — Day-by-day checklist with exact page ranges, progress bar, filters, saved plans library, focus timer, and native Android sharing (WhatsApp, Telegram, Gmail, Notes).

## Download APK
Open the **Actions** tab in this repository, click the latest **Build Android APK** run, and download **`StudyPace-release-apk`**.

## Build Locally
```bash
flutter pub get
flutter test
flutter build apk --release
```
The built APK will be at `build/app/outputs/flutter-apk/app-release.apk`.
