<div align="center">
  <img src="assets/images/shab_negar_emblem.png" alt="ShabNegar Logo" width="130" />

  <h1>ShabNegar • شب‌نگار</h1>
  <p><strong>Your thoughts. Your device. Zero clouds.</strong></p>

  <p>
    <!-- لینک مستقیم به همیشه آخرین فایل APK -->
    <a href="https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar.apk">
      <img src="https://img.shields.io/badge/Download_Latest_APK-0EA5E9?style=for-the-badge&logo=android&logoColor=white" alt="Download Latest APK" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Offline_First-100%25-8B5CF6?style=for-the-badge" alt="Offline First" />
  </p>
</div>

---

**ShabNegar** is a hyper-premium, privacy-first personal diary application built with Flutter. Designed with a stunning iOS-style **Liquid Glass aesthetic**, it uses raw GPU fragment shaders to create a living, breathing environment that reacts to your daily moods.

No servers. No data harvesting. No mandatory accounts. Just a beautiful, encrypted-free local vault for your memories.

## 📥 Get the App
You don't need to compile the code to use ShabNegar. Download the latest Android APK directly:

### [🚀 Click Here to Download ShabNegar](https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar.apk)

> **Note for iOS Users:** Due to Apple's App Store restrictions and the app's heavy reliance on local offline storage, an iOS binary is not publicly distributed here yet. You can clone the repo and build it locally via Xcode if you have an Apple Developer account.

---

## 📸 Glimpse of the Experience

<div align="center">
  <img src="assets/images/screenshots/preview_collage.jpeg" alt="ShabNegar App Preview" width="100%" />
</div>

---

## ✨ Standout Features

### 🎨 GPU-Powered Liquid Glass & Mood Shaders
Built for 120Hz displays, the app uses custom **Fragment Shaders** running on Flutter's Impeller engine. The background isn't static; it's a fluid, breathing aurora that dynamically shifts its color palette, wave physics, and atmospheric particles based on your selected mood (Joyful, Nostalgic, Lonely, Sad, etc.).

### 🎙️ C2-Smooth Voice Recorder & Media Vault
Record your thoughts using an interactive, Siri-inspired voice orb built with cubic Bezier mathematics that reacts to your real-time microphone amplitude. Attach photos, videos, and audio files which are securely copied into the app's isolated local vault.

### ✍️ Markdown-Driven Rich Editor
Write beautifully with a custom WYSIWYG editor that supports:
* Dynamic **Text Colors** & Formatting.
* **Inline Media Players** (Listen to audio or watch videos right inside the text).
* **GitHub-Style Callout Alerts** (Note, Tip, Important, Warning, Caution).
* Physical LTR/RTL Text Alignment.

### 📅 Dual Jalali & Gregorian Calendar
Seamlessly switch between English (Gregorian) and Persian (Jalali) calendars. Navigate time effortlessly with an iOS-style 3D cylindrical date wheel.

### 💨 "Thanos Snap" Deletion Effect
Deleting a memory shouldn't be boring. Watch your diary entries, tags, and media cards disintegrate into hundreds of tiny floating particles before they are wiped from your database forever.

### 🔒 Uncompromising Privacy & SNBK Backups
The app doesn't even have internet permissions. All your data lives inside an offline SQLite database. Export everything (Text + Media) instantly into a single `.shabnegar` binary archive for safe keeping, and restore it anytime.

---

## 🛠️ For Developers (Build it yourself)

Want to dive into the code? The architecture is clean, highly modular, and avoids heavy state management boilerplate where it isn't needed.

**Prerequisites:**
* Flutter SDK (3.x)
* Dart >= 3.5.0

**Run the project:**
```bash
# 1. Clone the repository
git clone https://github.com/PouyaBaniadam/shab_negar.git

# 2. Navigate to the directory
cd shab_negar

# 3. Get dependencies
flutter pub get

# 4. Generate localization files (English/Persian)
flutter gen-l10n

# 5. Run on your connected device
flutter run --release
```

## 📜 License
This project is open-source and available under the [MIT License](LICENSE).
