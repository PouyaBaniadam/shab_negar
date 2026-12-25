<div align="center">
  <img src="assets/images/shab_negar_emblem.png" alt="ShabNegar Logo" width="130" />

  <h1>ShabNegar • شب‌نگار</h1>
  <p>
    <strong>Your thoughts. Your device. Zero clouds.</strong><br />
    An offline-first, privacy-focused personal diary built with Flutter — featuring an iOS-inspired Liquid Glass aesthetic, dynamic mood shaders, bilingual Jalali & Gregorian calendars, rich WYSIWYG Markdown editing, and a portable local media vault across Android, Linux, and Windows.
  </p>

  <p>
    <a href="https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar.apk">
      <img src="https://img.shields.io/badge/Android-APK-10B981?style=for-the-badge&logo=android&logoColor=white" alt="Download Android APK" />
    </a>
    <a href="https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-linux-x64.deb">
      <img src="https://img.shields.io/badge/Linux-.DEB-F59E0B?style=for-the-badge&logo=linux&logoColor=white" alt="Download Linux DEB" />
    </a>
    <a href="https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-windows-setup.exe">
      <img src="https://img.shields.io/badge/Windows-Setup.EXE-0EA5E9?style=for-the-badge&logo=windows&logoColor=white" alt="Download Windows Installer" />
    </a>
  </p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%3E%3D3.12-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Offline--First-SQLite%20%2B%20Local%20Vault-10B981?style=flat-square" alt="Offline First" />
    <img src="https://img.shields.io/badge/Languages-Persian%20(RTL)%20%7C%20English%20(LTR)-8B5CF6?style=flat-square" alt="Languages" />
    <img src="https://img.shields.io/badge/License-MIT-F59E0B?style=flat-square" alt="License" />
  </p>
</div>

---

## 📥 Download

Grab the latest pre-built installer directly from [GitHub Releases](https://github.com/PouyaBaniadam/shab_negar/releases/latest) (or open the built-in **Other Platforms** sheet inside the app):

| Platform | Package | Notes |
| :---: | :--- | :--- |
| **Android** | [shabnegar.apk](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar.apk) | Direct offline APK (no internet permission) |
| **Linux (x64)** | [shabnegar-linux-x64.deb](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-linux-x64.deb) | Ubuntu/Debian/Mint — auto-installs `libgtk-3`, `libmpv`, `pulseaudio-utils`, `ffmpeg` |
| **Linux (Portable)** | [shabnegar-linux-x64.tar.gz](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-linux-x64.tar.gz) | Portable bundle for Arch, Fedora & other distros |
| **Windows (x64)** | [shabnegar-windows-setup.exe](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-windows-setup.exe) | Per-user Inno Setup installer (no admin required) |
| **Windows (Portable)** | [shabnegar-windows-x64.zip](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-windows-x64.zip) | Extract and run — no installation needed |

> **iOS / macOS:** Public binaries are not distributed yet due to App Store restrictions. You can clone the repository and build locally via Xcode.

---

## 📸 Preview

<div align="center">
  <img src="assets/images/screenshots/preview_collage.jpeg" alt="ShabNegar App Preview" width="100%" />
</div>

---

## ✨ Features

### 🎨 Liquid Glass, Mood Shaders & Fluid Physics
- **Hoisted Liquid Glass UI**: Powered by `liquid_glass_widgets` using `GlassBackdropGroup.hoisted` so headers, toolbars, docks, and floating controls share a single backdrop pass for smooth, cool performance.
- **13 Animated GPU Mood Atmospheres**: Custom fragment shader (`shaders/mood_atmosphere.frag`) with radial liquid shockwave transitions expanding from the tapped mood pill — including rain droplets for *Sad*, rising embers for *Angry*, sunlit bokeh for *Joyful*, and a noctilucent silk ribbon for *Neutral*.
  - Thermal-friendly design: 20 FPS steady ambient pacing, automatic pause during Focus Mode / active typing / backgrounding / Reduce Motion, lazy deferred compilation, and zero-cost static backdrop on the home screen.
- **Elastic Spring Physics (`LiquidSpringInteraction`)**: Hooke's-law press/release deformation, rubber-banded micro-drag, touch-tracked specular gleam, and haptics — with lazy controller allocation and stable tree identity.
- **Liquid Glass Toast Notifications (`DiaryGlassToast`)**: Dynamic-Island-style floating banners rendered in the root overlay (above sheets, keyboards, and docks) with semantic tones, entrance shimmer sweep, countdown hairline, and tap/swipe-up dismissal.
- **Thanos Snap Deletion (`ThanosSnapDeletable`)**: Disintegrates entries, tags, media embeds, alerts, and local backups into GPU particles — fine-grained on desktop, zero wrapper/controller cost when idle.
- **Animated Light & Dark Themes** (`animated_theme_switcher`) with theme-matched native/desktop launch splash screens (dark `#0A0D16` or light `#F2F5FA`, zero spinner freeze, zero white flash).

### 🖥️ Adaptive Desktop & Mobile Experience
- **Two-Pane Desktop Dashboard** (≥ 960 px):
  - Dedicated sidebar with **Today Hero Card**, balanced **Jalali / Gregorian Calendar**, **Monthly Mood Summary** (proportional mood bar & top counts), and full **Tags Cloud**.
  - Independent main pane featuring live **Search**, active multi-tag **`AND`** filter bar, and a responsive 1/2/3-column entry card grid with one-click Thanos deletion.
- **Clean Mobile Layout** (< 960 px): Calendar, Monthly Mood Summary, horizontal tags bar, live search, swipe-to-delete + trash button, and clear-glass floating compose button.
- **Silky Scrolling (`silky_scroll`)**: Ultra-smooth inertia across mouse wheel, `Shift` + wheel, trackpad, click-and-drag mouse gestures, and touch bouncing physics, with clean scrollbar gutter spacing.
- **Keyboard Ergonomics**: Global **`Esc`** closes topmost dialogs, sheets, fullscreen viewers, and pages (auto-saving edits and respecting the voice recorder lock); smart keyboard auto-scroll keeps the active typing line visible above the toolbar and media dock.
- **Bilingual (Persian RTL & English LTR)**: Full `.arb`-driven localization (`Vazirmatn` typography) with instant language toggling and proper BiDi rendering for file extensions and timestamps.

### 📅 Dual Calendar, Date Wheel, Search & Multi-Tag `AND`
- **Algorithmic Jalali (Shamsi) & Gregorian Calendars** (`shamsi_date`) requiring no yearly updates, with mood indicator dots and future-date locking.
- **iOS-Style 3D Cylindrical Date Wheel** (`CupertinoPicker`) with **live entry previews** and automatic snap-back on future dates.
- **Multi-Tag `AND` Filtering**: Select multiple tags simultaneously on **both** the Home screen and inside the **Tag Explorer Sheet** (`#tag1 & #tag2`) to intersect entries. Includes live **co-occurrence counts** on compatible tags, subtle dimming for zero-overlap tags, instant tag search, and individual/clear-all chips.
- **Instant Live Search**: Filters entries in real time across titles, body content, and tags (with Persian `ي`/`ی` and `ك`/`ک` normalization).

### ✍️ Markdown-Driven WYSIWYG Editor
- Powered by `flutter_quill` with a custom bidirectional **Quill ↔ Markdown codec** (`DiaryDocumentCodec`) and `flutter_markdown` reader mode.
- Supports **Headings (H1–H3)**, **Bold / Italic / Underline / Strikethrough**, **Text Colors**, **Physical Right/Center/Left Alignment**, **Bullet / Numbered / Checklists**, **Inline Code**, **Blockquotes**, **Links**, **Dividers**, and **GitHub-style Callout Alerts** (`NOTE`, `TIP`, `IMPORTANT`, `WARNING`, `CAUTION`).
- **Focus Mode**: Collapses mood & tag bars and pauses ambient shader motion for distraction-free writing.
- **Tag Autocomplete**: One-tap suggestions from previous days' tags (up to 5 tags per entry).
- **Optimized Toolbar**: Only rebuilds formatting controls when the active selection style actually changes.

### 🎙️ Local Media Vault & Siri-Style Voice Recorder
- Attach **Photos**, **Videos**, **Audio Files**, and **Voice Notes** — stored immutably inside the private `diary_vault` directory using **portable POSIX relative paths** (`media/<type>/<uuid>.<ext>`) so backups stay compatible across Android, Linux, and Windows. Automatic orphan-file cleanup keeps storage tidy.
- **Siri-Inspired Voice Recorder**: Zero-blur C2-smooth cubic Bezier crystal glass orb reacting to real-time microphone amplitude, morphing between microphone → checkmark ↔ 3-bar equalizer, with back/dismiss locking while recording.
- **Cross-Platform Media Viewers** (mobile native + lazily initialized `libmpv` on Linux & Windows):
  - Interactive LTR **waveform audio scrubber** sampled directly from local audio files (`just_audio` / `just_audio_media_kit`).
  - Video player with LTR scrub bar and seamless **fullscreen playback** (`video_player` / `video_player_media_kit`).
  - Image preview dialog with **fullscreen pinch-to-zoom & double-tap zoom** (`InteractiveViewer`).

### ⚡ Streaming Binary Backup (`.shabnegar` / `SNBK v2`)
- Single-action **Full Backup (Text + Media)** packed into a zero-compression `SNBK v2` `.shabnegar` binary archive inside a background `Isolate` (minimal RAM usage even for large video vaults, with backward compatibility for legacy `.diarybak` ZIP v1 files).
- Strict extension and binary magic-header validation (`SNBK` / `PK`).
- **Merge & Override Restore** plus a built-in browser for locally saved backups, and large-file streaming fallback (> 100 MB on mobile).

### 🔔 Smart 10:00 PM Daily Reminder *(Android, iOS, macOS)*
- Schedules a rolling 14-day local reminder at **22:00 (10 PM)** via `flutter_local_notifications` (`^22.3.3`) and `timezone` (`^0.11.2`).
- Automatically **skips tonight's notification** once today's entry is saved, and launches directly into today's editor when tapped.

---

## 🏗️ Project Structure

```text
shab_negar/
├── .github/workflows/
│   └── android-release.yml          # Multi-platform CI/CD (APK, DEB, tar.gz, Setup.exe, ZIP)
├── installer/windows/
│   └── shabnegar.iss                # Inno Setup script for Windows installer
├── shaders/
│   └── mood_atmosphere.frag         # 13-mood GPU fragment shader + shockwave transition
└── lib/
    ├── main.dart                    # Mobile splash, theme-matched desktop bootstrap, Esc handler
    ├── core/
    │   ├── theme/                   # AppTheme, DiaryPalette, DiaryGlassTheme
    │   ├── utils/                   # JalaliCalendarHelper, DesktopMediaHelper (lazy libmpv init)
    │   └── widgets/                 # AmbientGlassBackdrop, LiquidGlassSurface, DiaryGlassToast,
    │                                # DiarySilkyScroll, LiquidSpringInteraction,
    │                                # ThanosSnapDeletable, IosWheelDatePickerSheet
    ├── data/
    │   ├── local/                   # DatabaseHelper (SQLite schema & diary_vault manager)
    │   ├── repositories/            # SqliteDiaryRepository
    │   └── services/                # BackupService (SNBK v2), MediaVaultService,
    │                                # DailyReminderService, AppPreferencesService
    ├── domain/
    │   ├── models/                  # DiaryEntry, MediaAttachment, DiaryMood
    │   └── repositories/            # IDiaryRepository
    ├── features/
    │   ├── diary/                   # DiaryDetailScreen (Reader/Editor + smart IME auto-scroll)
    │   ├── editor/                  # Quill WYSIWYG editor, toolbar, codec, embeds
    │   ├── home/                    # Responsive HomeScreen + widgets (Calendar, TagExplorer,
    │   │                            # BackupOptions, PlatformDownloadsSheet)
    │   ├── markdown/                # Custom Markdown block/inline syntaxes & renderer
    │   └── media/                   # SiriVoiceRecorderSheet & Audio/Video/Image dialogs
    └── l10n/                        # app_en.arb, app_fa.arb & generated localizations
```

---

## 🚀 Getting Started (Build It Yourself)

### Prerequisites
- Flutter SDK (`>= 3.47.0`) / Dart (`>= 3.12.0`)
- **Linux build dependencies:**
  ```bash
  sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libmpv-dev mpv pulseaudio-utils ffmpeg
  ```
- **Windows:** Visual Studio with *Desktop development with C++* workload. (Windows uses Skia via `project.set_impeller_switch(flutter::ImpellerSwitch::Disabled)` in `windows/runner/main.cpp` for instant startup and glitch-free resizing.)

### Setup & Run
```bash
# 1. Clone the repository
git clone https://github.com/PouyaBaniadam/shab_negar.git
cd shab_negar

# 2. Get dependencies
flutter pub get

# 3. Generate localization files (English / Persian)
flutter gen-l10n

# 4. Run in release mode
flutter run --release            # Connected Android/iOS device
flutter run -d linux --release   # Linux desktop
flutter run -d windows --release # Windows desktop
```

### Automated Releases
Pushing a version tag matching `v*` (e.g., `git tag v1.0.9 && git push origin v1.0.9`) triggers GitHub Actions to build and publish all 5 release artifacts automatically (`.apk`, `.deb`, `.tar.gz`, `-setup.exe`, and `.zip`).

---

## 🔒 Privacy

ShabNegar is **100% offline**. There are no analytics, no telemetry, no cloud sync servers, no accounts, and no Android `INTERNET` permission. All entries, SQLite databases, and media attachments remain exclusively on your device unless you manually export a `.shabnegar` archive. External links (such as the in-app **Other Platforms** download sheet) simply hand off to your system browser.

---

## 📄 License

This project is open-source and available under the [MIT License](LICENSE).
