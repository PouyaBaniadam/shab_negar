<div align="center">
  <img src="assets/images/shab_negar_emblem.png" alt="ShabNegar Logo" width="110" />
  <h1>شب‌نگار • ShabNegar</h1>
  <p>
    <strong>An offline-first, privacy-focused personal diary with an iOS Liquid Glass aesthetic, bilingual Jalali & Gregorian calendars, rich WYSIWYG Markdown editing, and encrypted-free local media vaulting.</strong>
  </p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%3E%3D3.5-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Offline--First-SQLite%20%2B%20Local%20Vault-10B981?style=flat-square" alt="Offline First" />
    <img src="https://img.shields.io/badge/Languages-Persian%20(RTL)%20%7C%20English%20(LTR)-8B5CF6?style=flat-square" alt="Languages" />
    <img src="https://img.shields.io/badge/License-MIT-F59E0B?style=flat-square" alt="License" />
  </p>
</div>

---

## ✨ Features

### 🎨 Liquid Glass & Mood-Driven Atmosphere
- **Liquid Glass UI** powered by `liquid_glass_widgets` with animated Light & Dark themes (`animated_theme_switcher`).
- **Dynamic Aurora Backdrop**: Smoothly shifts ambient colors based on your selected mood — including a deep obsidian/charcoal atmosphere for reflective or sad days.
- **Bilingual (Persian & English)** with full RTL/LTR directionality, localized typography (`Vazirmatn`), and instant language switching.

### 📅 Dual Calendar & 3D iOS Date Wheel
- **Algorithmic Jalali (Shamsi) & Gregorian Calendars** (`shamsi_date`) requiring no yearly updates, with mood indicator dots and future-date locking.
- **iOS-Style 3D Cylindrical Date Wheel** (`CupertinoPicker`) for rapid date jumping with **live entry previews** and automatic snap-back on future dates.
- **Recent Edits Timeline** sorted by last update with tag filtering and swipe-to-delete.

### ✍️ Rich WYSIWYG Editor Stored as Clean Markdown
- Powered by `flutter_quill` with a custom bidirectional **Quill ↔ Markdown codec** (`DiaryDocumentCodec`) and `flutter_markdown` reader mode.
- Supports **Headings (H1–H3)**, **Bold / Italic / Underline / Strikethrough**, **Text Colors**, **Physical Right/Center/Left Alignment**, **Bullet / Numbered / Checklists**, **Inline Code**, **Blockquotes**, **Links**, **Dividers**, and **GitHub-style Alert Callouts** (`NOTE`, `TIP`, `IMPORTANT`, `WARNING`, `CAUTION`).
- **Distraction-Free Focus Mode** that collapses mood & tag bars while writing.

### 🎙️ Local Media Vault & Siri-Style Voice Recorder
- Capture or attach **Photos**, **Videos**, **Audio Files**, and **Voice Notes** — stored inside the app's private `diary_vault` directory with automatic orphan-file cleanup.
- **Siri-Inspired Voice Recorder**: Reactive fluid aurora orb animated directly around the record button in response to real-time microphone amplitude.
- **Built-in Media Viewers**:
    - Single-track interactive LTR **waveform audio scrubber** (`just_audio`).
    - Video player with LTR scrub bar (`video_player`).
    - Pinch-to-zoom image viewer (`InteractiveViewer`).

### ⚡ Ultra-Fast Streaming Backup (`SNBK v2`)
- Custom disk-to-disk streaming `.diarybak` container built inside a background `Isolate` (zero Deflate overhead and minimal RAM usage even for large video vaults), while remaining backward-compatible with legacy ZIP v1 backups.
- Two clean export options:
    - **Full Backup (Text + Media)**
    - **Text Only**
- **Merge & Override Restore**: Safely merges imported days into your local vault without wiping unrelated entries.

### 🔔 Smart 10:00 PM Daily Reminder
- Schedules a rolling 14-day local notification at **22:00 (10 PM)** via `flutter_local_notifications`.
- Automatically **skips tonight's notification** as soon as you write an entry for today, and opens today's editor directly when tapped.

---

## 📸 Screenshots

> _Add your app screenshots inside `docs/screenshots/` and link them below._

| Home & Calendar (Dark) | Rich Editor & Moods | Voice Recorder & Date Wheel |
| :---: | :---: | :---: |
| ![Home](docs/screenshots/home.png) | ![Editor](docs/screenshots/editor.png) | ![Recorder](docs/screenshots/recorder.png) |

---

## 🏗️ Project Structure

```text
lib/
├── core/
│   ├── theme/          # AppTheme, DiaryPalette tokens, GlassTheme
│   ├── utils/          # Jalali & Gregorian canonical YYYY-MM-DD helpers
│   └── widgets/        # AmbientGlassBackdrop, LiquidGlassSurface, IosWheelDatePickerSheet
├── data/
│   ├── local/          # SQLite schema & diary_vault directory manager
│   ├── repositories/   # SqliteDiaryRepository
│   └── services/       # BackupService (SNBK v2), MediaVaultService, DailyReminderService, AppPreferencesService
├── domain/
│   ├── models/         # DiaryEntry, MediaAttachment, DiaryMood
│   └── repositories/   # IDiaryRepository interface
├── features/
│   ├── diary/          # DiaryDetailScreen (Reader + Editor toggle)
│   ├── editor/         # Quill WYSIWYG editor, toolbar, codec, embeds (media, alerts, dividers)
│   ├── home/           # HomeScreen, JalaliCalendarCard, BackupOptionsSheet
│   ├── markdown/       # Custom Markdown block/inline syntaxes & renderer
│   └── media/          # SiriVoiceRecorderSheet & Audio/Video/Image dialogs
└── l10n/               # ARB localization files (en / fa) & generated classes
```

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (`3.x` / Dart `>=3.5.0`)
- Android Studio / Xcode (for mobile targets)

### Setup & Run
```bash
# 1. Install dependencies
flutter pub get

# 2. Generate localization files
flutter gen-l10n

# 3. (Optional) Regenerate app launcher icons
dart run flutter_launcher_icons

# 4. Run the app
flutter run
```

### Android Notes
- `android/app/build.gradle.kts` enables **core library desugaring** (`desugar_jdk_libs:2.1.4`) required by `flutter_local_notifications`.
- `AndroidManifest.xml` declares camera, microphone, media read permissions, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, and scheduled notification receivers.

---

## 🔒 Privacy

ShabNegar is **100% offline**. There are no analytics, no telemetry, no cloud sync servers, and no accounts. All entries, SQLite tables, and media attachments stay exclusively on your device unless you manually export a `.diarybak` file.

---

## 📄 License

This project is open-source and available under the [MIT License](LICENSE).