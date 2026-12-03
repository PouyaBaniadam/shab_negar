در ادامه پاسخ سوال درباره درگ‌کردن مدیاها و سپس فایل‌های کامل همه‌ی تغییرات را برایتان آورده‌ام:

---

### ۱. درباره امکان جابه‌جایی (Drag & Drop) مدیاها
به‌صورت صادقانه: **درگ‌انددراپ آزاد با انگشت داخل ادیتور متن (`QuillEditor`) در حال حاضر به‌صورت تمیز و پایدار شدنی نیست.**
دلیل فنی‌اش این است که تمام متن و مدیاها درون یک ویجت یکپارچه‌ی `QuillEditor` قرار دارند و خود `QuillEditor` تمام ژست‌های لمسی، اسکرول و انتخاب متن (Text Selection) را می‌دزدد؛ ضمن اینکه پکیج `flutter_quill` در نسخه فعلی پشتیبانی استانداردی از DragTarget بین خطوط پاراگراف‌ها ندارد و در `Embed`ها هم باگ `documentOffset` دارد. اگر اصرار به درگ کردن داخل متن باشد باعث باگ انتخاب متن یا خرابی ساختار Delta می‌شود. (در آینده تنها روش کم‌ریسک و تمیز، اضافه کردن دکمه ساده `▲ / ▼` برای بالا/پایین بردن کارت مدیاست، نه درگ با انگشت).

---

### ۲. تغییرات انجام‌شده در کدها
1. **۴ احساس (Mood) جدید و کاربردی اضافه شد:**
    - **امیدوار (`hopeful`)**: افق طلوع روشن با پرتوهای طلایی-فیروزه‌ای تیز
    - **الهام‌گرفته (`inspired`)**: امواج منشوری فیروزه‌ای-طلایی و جرقه‌های کریستالی
    - **دلتنگ (`nostalgic`)**: فضای غروب گرم کهربایی-آلبالویی با ذرات نور معلق
    - **تنها (`lonely`)**: آسمان لاجوردی نیمه‌شب با خط افق سرد و ستاره‌های تیز
2. **بهینه‌سازی و تیزتر شدن افکت‌های شیدر (`shaders/mood_atmosphere.frag`):**
    - به‌جای هاله‌های محو و پربازده، از لبه‌های انکساری تیز (Sharp Crest Lines)، کاستیک‌های کریستالی آب، قطرات باران شفاف‌تر و پرتوهای دقیق‌تر استفاده شده تا هم تصویر شارپ‌تر و زیباتر شود و هم بار پردازشی GPU کمتر شود.
3. **چیدمان جدید نوار ابزار ادیتور (`diary_editor_toolbar.dart`):**
    - **کد درون‌خطی (`Inline Code`)** حذف شد.
    - **Undo و Redo** به **ابتدای نوار ابزار** آورده شدند تا همیشه بدون اسکرول در دسترس باشند.
    - **خط جداکننده (`---`)** و **چک‌لیست و لیست‌ها** به بخش اول و کنار استایل‌های اصلی متن منتقل شدند.
    - **تیترها (H1, H2, H3)**، **کادر هشدار / نقل‌قول / لینک** و **چینش (راست/وسط/چپ)** به شکل منظم و کاربردی‌تری مرتب شدند.

---

### ۳. فایل‌های کامل برای جایگزینی

#### ۱) `lib/domain/models/mood.dart`
```dart
import 'package:flutter/material.dart';
import '../../l10n/l10n_extension.dart';

enum DiaryMood {
  neutral('neutral', Icons.cloud_outlined, Color(0xFF64748B)),
  joyful('joyful', Icons.wb_sunny_rounded, Color(0xFFFFB300)),
  calm('calm', Icons.spa_rounded, Color(0xFF00C48C)),
  grateful('grateful', Icons.favorite_rounded, Color(0xFFFF2E7E)),
  hopeful('hopeful', Icons.wb_twilight_rounded, Color(0xFF0EA5E9)),
  inspired('inspired', Icons.tips_and_updates_rounded, Color(0xFF14B8A6)),
  excited('excited', Icons.auto_awesome_rounded, Color(0xFF8B3DFF)),
  nostalgic('nostalgic', Icons.filter_vintage_rounded, Color(0xFFE07A5F)),
  tired('tired', Icons.bedtime_rounded, Color(0xFF4F46E5)),
  anxious('anxious', Icons.air_rounded, Color(0xFFFF6D00)),
  lonely('lonely', Icons.nights_stay_rounded, Color(0xFF1E3A8A)),
  sad('sad', Icons.water_drop_rounded, Color(0xFF1A1F2B)),
  angry('angry', Icons.local_fire_department_rounded, Color(0xFFFF1E38));

  final String key;
  final IconData icon;
  final Color color;

  const DiaryMood(this.key, this.icon, this.color);

  bool get isDarkTone => this == DiaryMood.sad || this == DiaryMood.lonely;

  /// Keeps deep obsidian/sapphire look on surfaces while keeping icons readable in dark mode.
  Color iconColorFor(bool isLight) {
    if (this == DiaryMood.sad) {
      return isLight ? const Color(0xFF1A1F2B) : const Color(0xFF94A3B8);
    }
    if (this == DiaryMood.lonely) {
      return isLight ? const Color(0xFF1E3A8A) : const Color(0xFF93C5FD);
    }
    return color;
  }

  static DiaryMood? fromKey(String? value) {
    if (value == null) return null;
    for (final m in DiaryMood.values) {
      if (m.key == value) return m;
    }
    return null;
  }

  String localizedLabel(BuildContext context) {
    final l = context.l10n;
    return switch (this) {
      DiaryMood.neutral => l.moodNeutral,
      DiaryMood.joyful => l.moodJoyful,
      DiaryMood.calm => l.moodCalm,
      DiaryMood.grateful => l.moodGrateful,
      DiaryMood.hopeful => l.moodHopeful,
      DiaryMood.inspired => l.moodInspired,
      DiaryMood.excited => l.moodExcited,
      DiaryMood.nostalgic => l.moodNostalgic,
      DiaryMood.tired => l.moodTired,
      DiaryMood.anxious => l.moodAnxious,
      DiaryMood.lonely => l.moodLonely,
      DiaryMood.sad => l.moodSad,
      DiaryMood.angry => l.moodAngry,
    };
  }
}
```

---

#### ۲) `lib/l10n/app_en.arb`
```json
{
  "@@locale": "en",
  "appTitle": "ShabNegar",
  "navCalendar": "Calendar",
  "navTimeline": "Entries",
  "editMode": "Edit",
  "readMode": "Done",
  "entryTitleHint": "Day title...",
  "entryBodyHint": "Write your thoughts...",
  "emptyEntryPrompt": "Nothing written for this day yet. Tap the pencil to start.",
  "tagsLabel": "Tags",
  "addTagHint": "Add tag...",
  "filterByTag": "Tag: #{tag}",
  "@filterByTag": {
    "placeholders": {
      "tag": { "type": "String" }
    }
  },
  "clearFilter": "Clear",
  "moodLabel": "Mood",
  "moodJoyful": "Joyful",
  "moodCalm": "Calm",
  "moodGrateful": "Grateful",
  "moodHopeful": "Hopeful",
  "moodInspired": "Inspired",
  "moodExcited": "Excited",
  "moodNostalgic": "Nostalgic",
  "moodNeutral": "Neutral",
  "moodTired": "Tired",
  "moodAnxious": "Anxious",
  "moodLonely": "Lonely",
  "moodSad": "Sad",
  "moodAngry": "Angry",
  "mediaPlayAudio": "Play Audio",
  "mediaPlayVideo": "Play Video",
  "mediaViewImage": "View Image",
  "mediaMissingFile": "Media file not found locally",
  "mediaInsertImage": "Photo",
  "mediaInsertVideo": "Video",
  "mediaInsertAudio": "Voice / Audio",
  "mediaCaptureCamera": "Take with Camera",
  "mediaPickGallery": "Choose from Gallery",
  "mediaRecordVideo": "Record Video",
  "mediaRecordVoice": "Record Voice",
  "mediaImportAudio": "Import Audio File",
  "recorderSave": "Attach Voice",
  "backupExport": "Export Backup",
  "backupRestore": "Restore Backup",
  "backupSuccess": "Backup exported successfully",
  "restoreSuccess": "Backup restored successfully",
  "cancel": "Cancel",
  "delete": "Delete",
  "replace": "Replace",
  "toolbarUndo": "Undo",
  "toolbarRedo": "Redo",
  "toolbarBold": "Bold",
  "toolbarItalic": "Italic",
  "toolbarUnderline": "Underline",
  "toolbarStrikethrough": "Strikethrough",
  "toolbarInlineCode": "Inline Code",
  "toolbarBlockquote": "Quote",
  "toolbarGithubAlert": "Alert Callout",
  "toolbarBulletList": "Bullet List",
  "toolbarNumberedList": "Numbered List",
  "toolbarChecklist": "Checklist",
  "toolbarInsertLink": "Insert Link",
  "toolbarInsertDivider": "Divider",
  "toolbarAlignRight": "Align Right",
  "toolbarAlignCenter": "Align Center",
  "toolbarAlignLeft": "Align Left",
  "alertDialogTitle": "Insert Callout Alert",
  "alertNote": "Note",
  "alertTip": "Tip",
  "alertImportant": "Important",
  "alertWarning": "Warning",
  "alertCaution": "Caution",
  "alertBodyPlaceholder": "Write your callout text here...",
  "linkDialogTitle": "Insert Link",
  "linkDisplayText": "Display text",
  "linkUrl": "URL",
  "linkApply": "Apply",
  "linkRemove": "Remove",
  "toolbarTextColor": "Text Color",
  "colorPickerTitle": "Text Color",
  "colorPickerReset": "Default Color",
  "focusModeTooltip": "Focus Mode",
  "exitFocusModeTooltip": "Exit Focus Mode",
  "recentEditsTitle": "Recent Edits",
  "recentEditsEmpty": "No entries yet. Tap a day on the calendar to start writing.",
  "deleteDayTitle": "Delete this day?",
  "deleteDayMessage": "This entry and all its attached photos, videos, and voice notes will be permanently removed from your device.",
  "deleteDayAction": "Delete Day",
  "deleteDayTooltip": "Delete entry",
  "backupImportSuccess": "Backup imported and merged",
  "alertEditTitle": "Edit Callout Alert",
  "alertBodyHint": "Write callout text here...",
  "backupSheetTitle": "Backup",
  "backupModeFullTitle": "Full Backup (Text + Media)",
  "backupModeTextOnlyTitle": "Text Only",
  "backupDaysCount": "{count} days",
  "@backupDaysCount": {
    "placeholders": {
      "count": { "type": "String" }
    }
  },
  "backupSavedToFolder": "Saved to: {path}",
  "@backupSavedToFolder": {
    "placeholders": {
      "path": { "type": "String" }
    }
  },
  "backupNothingToExport": "No entries to back up",
  "backupError": "Backup failed",
  "backupPickFromDevice": "Choose file from storage",
  "backupLocalFiles": "Saved in app",
  "dateJumpTitle": "Jump to Date",
  "dateJumpToday": "Today",
  "dateJumpNoEntry": "No entry for this date",
  "dateJumpOpenEntry": "Open",
  "dateJumpWriteEntry": "Write",
  "reminderChannelName": "Daily Reminder",
  "reminderChannelDesc": "10 PM reminder when today has no diary entry",
  "reminderNotificationTitle": "ShabNegar is waiting",
  "reminderNotificationBody": "You haven't written anything today. Want to record today's memories?"
}
```

---

#### ۳) `lib/l10n/app_fa.arb`
```json
{
  "@@locale": "fa",
  "appTitle": "شب‌نگار",
  "navCalendar": "تقویم",
  "navTimeline": "نوشته‌ها",
  "editMode": "ویرایش",
  "readMode": "ذخیره",
  "entryTitleHint": "عنوان این روز...",
  "entryBodyHint": "خاطراتت را بنویس...",
  "emptyEntryPrompt": "هنوز برای این روز چیزی نوشته نشده. روی مداد بزن و شروع کن.",
  "tagsLabel": "تگ‌ها",
  "addTagHint": "افزودن تگ...",
  "filterByTag": "تگ: #{tag}",
  "clearFilter": "حذف فیلتر",
  "moodLabel": "حال‌وهوا",
  "moodJoyful": "خوشحال",
  "moodCalm": "آرام",
  "moodGrateful": "قدردان",
  "moodHopeful": "امیدوار",
  "moodInspired": "الهام‌گرفته",
  "moodExcited": "پرذوق",
  "moodNostalgic": "دلتنگ",
  "moodNeutral": "معمولی",
  "moodTired": "خسته",
  "moodAnxious": "مضطرب",
  "moodLonely": "تنها",
  "moodSad": "غمگین",
  "moodAngry": "عصبانی",
  "mediaPlayAudio": "پخش صدا",
  "mediaPlayVideo": "پخش ویدیو",
  "mediaViewImage": "نمایش تصویر",
  "mediaMissingFile": "فایل مدیا در حافظه پیدا نشد",
  "mediaInsertImage": "عکس",
  "mediaInsertVideo": "ویدیو",
  "mediaInsertAudio": "ویس / صدا",
  "mediaCaptureCamera": "عکاسی با دوربین",
  "mediaPickGallery": "انتخاب از گالری",
  "mediaRecordVideo": "فیلم‌برداری",
  "mediaRecordVoice": "ضبط ویس",
  "mediaImportAudio": "آپلود فایل صوتی",
  "recorderSave": "افزودن ویس",
  "backupExport": "گرفتن بکاپ",
  "backupRestore": "بازیابی بکاپ",
  "backupSuccess": "بکاپ با موفقیت ساخته شد",
  "restoreSuccess": "اطلاعات با موفقیت بازیابی شد",
  "cancel": "انصراف",
  "delete": "حذف",
  "replace": "جایگزینی",
  "toolbarUndo": "بازگشت",
  "toolbarRedo": "انجام مجدد",
  "toolbarBold": "بولد",
  "toolbarItalic": "ایتالیک",
  "toolbarUnderline": "زیرخط",
  "toolbarStrikethrough": "خط‌خورده",
  "toolbarInlineCode": "کد درون‌خطی",
  "toolbarBlockquote": "نقل‌قول",
  "toolbarGithubAlert": "کادر هشدار",
  "toolbarBulletList": "لیست نقطه‌ای",
  "toolbarNumberedList": "لیست شماره‌دار",
  "toolbarChecklist": "چک‌لیست",
  "toolbarInsertLink": "درج لینک",
  "toolbarInsertDivider": "خط جداکننده",
  "toolbarAlignRight": "راست‌چین",
  "toolbarAlignCenter": "وسط‌چین",
  "toolbarAlignLeft": "چپ‌چین",
  "alertDialogTitle": "انتخاب کادر هشدار",
  "alertNote": "نکته",
  "alertTip": "پیشنهاد",
  "alertImportant": "مهم",
  "alertWarning": "هشدار",
  "alertCaution": "احتیاط",
  "alertBodyPlaceholder": "متن کادر را اینجا بنویسید...",
  "linkDialogTitle": "درج لینک",
  "linkDisplayText": "متن نمایشی",
  "linkUrl": "آدرس لینک",
  "linkApply": "اعمال",
  "linkRemove": "حذف لینک",
  "toolbarTextColor": "رنگ متن",
  "colorPickerTitle": "انتخاب رنگ متن",
  "colorPickerReset": "رنگ پیش‌فرض",
  "focusModeTooltip": "حالت تمرکز",
  "exitFocusModeTooltip": "خروج از حالت تمرکز",
  "recentEditsTitle": "آخرین ویرایش‌ها",
  "recentEditsEmpty": "هنوز یادداشتی ننوشته‌ای. روی یک روز در تقویم بزن و شروع کن.",
  "deleteDayTitle": "حذف این روز؟",
  "deleteDayMessage": "نوشته و تمام عکس‌ها، ویدیوها و ویس‌های این روز برای همیشه از حافظه پاک می‌شوند.",
  "deleteDayAction": "حذف کامل",
  "deleteDayTooltip": "حذف یادداشت",
  "backupImportSuccess": "بکاپ با موفقیت وارد و ادغام شد",
  "alertEditTitle": "ویرایش کادر هشدار",
  "alertBodyHint": "متن کادر را اینجا بنویسید...",
  "backupSheetTitle": "بکاپ",
  "backupModeFullTitle": "بکاپ کامل (متن + مدیا)",
  "backupModeTextOnlyTitle": "فقط متن",
  "backupDaysCount": "{count} روز",
  "backupSavedToFolder": "ذخیره شد در: {path}",
  "backupNothingToExport": "یادداشتی برای بکاپ وجود ندارد",
  "backupError": "خطا در بکاپ",
  "backupPickFromDevice": "انتخاب فایل از حافظه",
  "backupLocalFiles": "بکاپ‌های ذخیره‌شده در برنامه",
  "dateJumpTitle": "انتخاب تاریخ",
  "dateJumpToday": "امروز",
  "dateJumpNoEntry": "برای این تاریخ یادداشتی ثبت نشده",
  "dateJumpOpenEntry": "مشاهده",
  "dateJumpWriteEntry": "نوشتن",
  "reminderChannelName": "یادآور روزانه",
  "reminderChannelDesc": "یادآوری ساعت ۱۰ شب در صورت ثبت نکردن خاطره امروز",
  "reminderNotificationTitle": "شب‌نگار منتظر توئه",
  "reminderNotificationBody": "امروز هنوز چیزی ننوشتی! می‌خوای خاطرات امروز رو ثبت کنی؟"
}
```

---

#### ۴) `lib/l10n/app_localizations.dart`
```dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fa')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ShabNegar'**
  String get appTitle;

  /// No description provided for @navCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get navCalendar;

  /// No description provided for @navTimeline.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get navTimeline;

  /// No description provided for @editMode.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editMode;

  /// No description provided for @readMode.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get readMode;

  /// No description provided for @entryTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Day title...'**
  String get entryTitleHint;

  /// No description provided for @entryBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Write your thoughts...'**
  String get entryBodyHint;

  /// No description provided for @emptyEntryPrompt.
  ///
  /// In en, this message translates to:
  /// **'Nothing written for this day yet. Tap the pencil to start.'**
  String get emptyEntryPrompt;

  /// No description provided for @tagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsLabel;

  /// No description provided for @addTagHint.
  ///
  /// In en, this message translates to:
  /// **'Add tag...'**
  String get addTagHint;

  /// No description provided for @filterByTag.
  ///
  /// In en, this message translates to:
  /// **'Tag: #{tag}'**
  String filterByTag(String tag);

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearFilter;

  /// No description provided for @moodLabel.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get moodLabel;

  /// No description provided for @moodJoyful.
  ///
  /// In en, this message translates to:
  /// **'Joyful'**
  String get moodJoyful;

  /// No description provided for @moodCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get moodCalm;

  /// No description provided for @moodGrateful.
  ///
  /// In en, this message translates to:
  /// **'Grateful'**
  String get moodGrateful;

  /// No description provided for @moodHopeful.
  ///
  /// In en, this message translates to:
  /// **'Hopeful'**
  String get moodHopeful;

  /// No description provided for @moodInspired.
  ///
  /// In en, this message translates to:
  /// **'Inspired'**
  String get moodInspired;

  /// No description provided for @moodExcited.
  ///
  /// In en, this message translates to:
  /// **'Excited'**
  String get moodExcited;

  /// No description provided for @moodNostalgic.
  ///
  /// In en, this message translates to:
  /// **'Nostalgic'**
  String get moodNostalgic;

  /// No description provided for @moodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get moodNeutral;

  /// No description provided for @moodTired.
  ///
  /// In en, this message translates to:
  /// **'Tired'**
  String get moodTired;

  /// No description provided for @moodAnxious.
  ///
  /// In en, this message translates to:
  /// **'Anxious'**
  String get moodAnxious;

  /// No description provided for @moodLonely.
  ///
  /// In en, this message translates to:
  /// **'Lonely'**
  String get moodLonely;

  /// No description provided for @moodSad.
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get moodSad;

  /// No description provided for @moodAngry.
  ///
  /// In en, this message translates to:
  /// **'Angry'**
  String get moodAngry;

  /// No description provided for @mediaPlayAudio.
  ///
  /// In en, this message translates to:
  /// **'Play Audio'**
  String get mediaPlayAudio;

  /// No description provided for @mediaPlayVideo.
  ///
  /// In en, this message translates to:
  /// **'Play Video'**
  String get mediaPlayVideo;

  /// No description provided for @mediaViewImage.
  ///
  /// In en, this message translates to:
  /// **'View Image'**
  String get mediaViewImage;

  /// No description provided for @mediaMissingFile.
  ///
  /// In en, this message translates to:
  /// **'Media file not found locally'**
  String get mediaMissingFile;

  /// No description provided for @mediaInsertImage.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get mediaInsertImage;

  /// No description provided for @mediaInsertVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get mediaInsertVideo;

  /// No description provided for @mediaInsertAudio.
  ///
  /// In en, this message translates to:
  /// **'Voice / Audio'**
  String get mediaInsertAudio;

  /// No description provided for @mediaCaptureCamera.
  ///
  /// In en, this message translates to:
  /// **'Take with Camera'**
  String get mediaCaptureCamera;

  /// No description provided for @mediaPickGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get mediaPickGallery;

  /// No description provided for @mediaRecordVideo.
  ///
  /// In en, this message translates to:
  /// **'Record Video'**
  String get mediaRecordVideo;

  /// No description provided for @mediaRecordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record Voice'**
  String get mediaRecordVoice;

  /// No description provided for @mediaImportAudio.
  ///
  /// In en, this message translates to:
  /// **'Import Audio File'**
  String get mediaImportAudio;

  /// No description provided for @recorderSave.
  ///
  /// In en, this message translates to:
  /// **'Attach Voice'**
  String get recorderSave;

  /// No description provided for @backupExport.
  ///
  /// In en, this message translates to:
  /// **'Export Backup'**
  String get backupExport;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore Backup'**
  String get backupRestore;

  /// No description provided for @backupSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup exported successfully'**
  String get backupSuccess;

  /// No description provided for @restoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup restored successfully'**
  String get restoreSuccess;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @toolbarUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get toolbarUndo;

  /// No description provided for @toolbarRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get toolbarRedo;

  /// No description provided for @toolbarBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get toolbarBold;

  /// No description provided for @toolbarItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get toolbarItalic;

  /// No description provided for @toolbarUnderline.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get toolbarUnderline;

  /// No description provided for @toolbarStrikethrough.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get toolbarStrikethrough;

  /// No description provided for @toolbarInlineCode.
  ///
  /// In en, this message translates to:
  /// **'Inline Code'**
  String get toolbarInlineCode;

  /// No description provided for @toolbarBlockquote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get toolbarBlockquote;

  /// No description provided for @toolbarGithubAlert.
  ///
  /// In en, this message translates to:
  /// **'Alert Callout'**
  String get toolbarGithubAlert;

  /// No description provided for @toolbarBulletList.
  ///
  /// In en, this message translates to:
  /// **'Bullet List'**
  String get toolbarBulletList;

  /// No description provided for @toolbarNumberedList.
  ///
  /// In en, this message translates to:
  /// **'Numbered List'**
  String get toolbarNumberedList;

  /// No description provided for @toolbarChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get toolbarChecklist;

  /// No description provided for @toolbarInsertLink.
  ///
  /// In en, this message translates to:
  /// **'Insert Link'**
  String get toolbarInsertLink;

  /// No description provided for @toolbarInsertDivider.
  ///
  /// In en, this message translates to:
  /// **'Divider'**
  String get toolbarInsertDivider;

  /// No description provided for @toolbarAlignRight.
  ///
  /// In en, this message translates to:
  /// **'Align Right'**
  String get toolbarAlignRight;

  /// No description provided for @toolbarAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Align Center'**
  String get toolbarAlignCenter;

  /// No description provided for @toolbarAlignLeft.
  ///
  /// In en, this message translates to:
  /// **'Align Left'**
  String get toolbarAlignLeft;

  /// No description provided for @alertDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Insert Callout Alert'**
  String get alertDialogTitle;

  /// No description provided for @alertNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get alertNote;

  /// No description provided for @alertTip.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get alertTip;

  /// No description provided for @alertImportant.
  ///
  /// In en, this message translates to:
  /// **'Important'**
  String get alertImportant;

  /// No description provided for @alertWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get alertWarning;

  /// No description provided for @alertCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get alertCaution;

  /// No description provided for @alertBodyPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Write your callout text here...'**
  String get alertBodyPlaceholder;

  /// No description provided for @linkDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Insert Link'**
  String get linkDialogTitle;

  /// No description provided for @linkDisplayText.
  ///
  /// In en, this message translates to:
  /// **'Display text'**
  String get linkDisplayText;

  /// No description provided for @linkUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get linkUrl;

  /// No description provided for @linkApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get linkApply;

  /// No description provided for @linkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get linkRemove;

  /// No description provided for @toolbarTextColor.
  ///
  /// In en, this message translates to:
  /// **'Text Color'**
  String get toolbarTextColor;

  /// No description provided for @colorPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Text Color'**
  String get colorPickerTitle;

  /// No description provided for @colorPickerReset.
  ///
  /// In en, this message translates to:
  /// **'Default Color'**
  String get colorPickerReset;

  /// No description provided for @focusModeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Focus Mode'**
  String get focusModeTooltip;

  /// No description provided for @exitFocusModeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Exit Focus Mode'**
  String get exitFocusModeTooltip;

  /// No description provided for @recentEditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Edits'**
  String get recentEditsTitle;

  /// No description provided for @recentEditsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No entries yet. Tap a day on the calendar to start writing.'**
  String get recentEditsEmpty;

  /// No description provided for @deleteDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this day?'**
  String get deleteDayTitle;

  /// No description provided for @deleteDayMessage.
  ///
  /// In en, this message translates to:
  /// **'This entry and all its attached photos, videos, and voice notes will be permanently removed from your device.'**
  String get deleteDayMessage;

  /// No description provided for @deleteDayAction.
  ///
  /// In en, this message translates to:
  /// **'Delete Day'**
  String get deleteDayAction;

  /// No description provided for @deleteDayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get deleteDayTooltip;

  /// No description provided for @backupImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup imported and merged'**
  String get backupImportSuccess;

  /// No description provided for @alertEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Callout Alert'**
  String get alertEditTitle;

  /// No description provided for @alertBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Write callout text here...'**
  String get alertBodyHint;

  /// No description provided for @backupSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupSheetTitle;

  /// No description provided for @backupModeFullTitle.
  ///
  /// In en, this message translates to:
  /// **'Full Backup (Text + Media)'**
  String get backupModeFullTitle;

  /// No description provided for @backupModeTextOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Text Only'**
  String get backupModeTextOnlyTitle;

  /// No description provided for @backupDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String backupDaysCount(String count);

  /// No description provided for @backupSavedToFolder.
  ///
  /// In en, this message translates to:
  /// **'Saved to: {path}'**
  String backupSavedToFolder(String path);

  /// No description provided for @backupNothingToExport.
  ///
  /// In en, this message translates to:
  /// **'No entries to back up'**
  String get backupNothingToExport;

  /// No description provided for @backupError.
  ///
  /// In en, this message translates to:
  /// **'Backup failed'**
  String get backupError;

  /// No description provided for @backupPickFromDevice.
  ///
  /// In en, this message translates to:
  /// **'Choose file from storage'**
  String get backupPickFromDevice;

  /// No description provided for @backupLocalFiles.
  ///
  /// In en, this message translates to:
  /// **'Saved in app'**
  String get backupLocalFiles;

  /// No description provided for @dateJumpTitle.
  ///
  /// In en, this message translates to:
  /// **'Jump to Date'**
  String get dateJumpTitle;

  /// No description provided for @dateJumpToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateJumpToday;

  /// No description provided for @dateJumpNoEntry.
  ///
  /// In en, this message translates to:
  /// **'No entry for this date'**
  String get dateJumpNoEntry;

  /// No description provided for @dateJumpOpenEntry.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get dateJumpOpenEntry;

  /// No description provided for @dateJumpWriteEntry.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get dateJumpWriteEntry;

  /// No description provided for @reminderChannelName.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminder'**
  String get reminderChannelName;

  /// No description provided for @reminderChannelDesc.
  ///
  /// In en, this message translates to:
  /// **'10 PM reminder when today has no diary entry'**
  String get reminderChannelDesc;

  /// No description provided for @reminderNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'ShabNegar is waiting'**
  String get reminderNotificationTitle;

  /// No description provided for @reminderNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t written anything today. Want to record today\'s memories?'**
  String get reminderNotificationBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
```

---

#### ۵) `lib/l10n/app_localizations_en.dart`
```dart
// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ShabNegar';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navTimeline => 'Entries';

  @override
  String get editMode => 'Edit';

  @override
  String get readMode => 'Done';

  @override
  String get entryTitleHint => 'Day title...';

  @override
  String get entryBodyHint => 'Write your thoughts...';

  @override
  String get emptyEntryPrompt =>
      'Nothing written for this day yet. Tap the pencil to start.';

  @override
  String get tagsLabel => 'Tags';

  @override
  String get addTagHint => 'Add tag...';

  @override
  String filterByTag(String tag) {
    return 'Tag: #$tag';
  }

  @override
  String get clearFilter => 'Clear';

  @override
  String get moodLabel => 'Mood';

  @override
  String get moodJoyful => 'Joyful';

  @override
  String get moodCalm => 'Calm';

  @override
  String get moodGrateful => 'Grateful';

  @override
  String get moodHopeful => 'Hopeful';

  @override
  String get moodInspired => 'Inspired';

  @override
  String get moodExcited => 'Excited';

  @override
  String get moodNostalgic => 'Nostalgic';

  @override
  String get moodNeutral => 'Neutral';

  @override
  String get moodTired => 'Tired';

  @override
  String get moodAnxious => 'Anxious';

  @override
  String get moodLonely => 'Lonely';

  @override
  String get moodSad => 'Sad';

  @override
  String get moodAngry => 'Angry';

  @override
  String get mediaPlayAudio => 'Play Audio';

  @override
  String get mediaPlayVideo => 'Play Video';

  @override
  String get mediaViewImage => 'View Image';

  @override
  String get mediaMissingFile => 'Media file not found locally';

  @override
  String get mediaInsertImage => 'Photo';

  @override
  String get mediaInsertVideo => 'Video';

  @override
  String get mediaInsertAudio => 'Voice / Audio';

  @override
  String get mediaCaptureCamera => 'Take with Camera';

  @override
  String get mediaPickGallery => 'Choose from Gallery';

  @override
  String get mediaRecordVideo => 'Record Video';

  @override
  String get mediaRecordVoice => 'Record Voice';

  @override
  String get mediaImportAudio => 'Import Audio File';

  @override
  String get recorderSave => 'Attach Voice';

  @override
  String get backupExport => 'Export Backup';

  @override
  String get backupRestore => 'Restore Backup';

  @override
  String get backupSuccess => 'Backup exported successfully';

  @override
  String get restoreSuccess => 'Backup restored successfully';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get replace => 'Replace';

  @override
  String get toolbarUndo => 'Undo';

  @override
  String get toolbarRedo => 'Redo';

  @override
  String get toolbarBold => 'Bold';

  @override
  String get toolbarItalic => 'Italic';

  @override
  String get toolbarUnderline => 'Underline';

  @override
  String get toolbarStrikethrough => 'Strikethrough';

  @override
  String get toolbarInlineCode => 'Inline Code';

  @override
  String get toolbarBlockquote => 'Quote';

  @override
  String get toolbarGithubAlert => 'Alert Callout';

  @override
  String get toolbarBulletList => 'Bullet List';

  @override
  String get toolbarNumberedList => 'Numbered List';

  @override
  String get toolbarChecklist => 'Checklist';

  @override
  String get toolbarInsertLink => 'Insert Link';

  @override
  String get toolbarInsertDivider => 'Divider';

  @override
  String get toolbarAlignRight => 'Align Right';

  @override
  String get toolbarAlignCenter => 'Align Center';

  @override
  String get toolbarAlignLeft => 'Align Left';

  @override
  String get alertDialogTitle => 'Insert Callout Alert';

  @override
  String get alertNote => 'Note';

  @override
  String get alertTip => 'Tip';

  @override
  String get alertImportant => 'Important';

  @override
  String get alertWarning => 'Warning';

  @override
  String get alertCaution => 'Caution';

  @override
  String get alertBodyPlaceholder => 'Write your callout text here...';

  @override
  String get linkDialogTitle => 'Insert Link';

  @override
  String get linkDisplayText => 'Display text';

  @override
  String get linkUrl => 'URL';

  @override
  String get linkApply => 'Apply';

  @override
  String get linkRemove => 'Remove';

  @override
  String get toolbarTextColor => 'Text Color';

  @override
  String get colorPickerTitle => 'Text Color';

  @override
  String get colorPickerReset => 'Default Color';

  @override
  String get focusModeTooltip => 'Focus Mode';

  @override
  String get exitFocusModeTooltip => 'Exit Focus Mode';

  @override
  String get recentEditsTitle => 'Recent Edits';

  @override
  String get recentEditsEmpty =>
      'No entries yet. Tap a day on the calendar to start writing.';

  @override
  String get deleteDayTitle => 'Delete this day?';

  @override
  String get deleteDayMessage =>
      'This entry and all its attached photos, videos, and voice notes will be permanently removed from your device.';

  @override
  String get deleteDayAction => 'Delete Day';

  @override
  String get deleteDayTooltip => 'Delete entry';

  @override
  String get backupImportSuccess => 'Backup imported and merged';

  @override
  String get alertEditTitle => 'Edit Callout Alert';

  @override
  String get alertBodyHint => 'Write callout text here...';

  @override
  String get backupSheetTitle => 'Backup';

  @override
  String get backupModeFullTitle => 'Full Backup (Text + Media)';

  @override
  String get backupModeTextOnlyTitle => 'Text Only';

  @override
  String backupDaysCount(String count) {
    return '$count days';
  }

  @override
  String backupSavedToFolder(String path) {
    return 'Saved to: $path';
  }

  @override
  String get backupNothingToExport => 'No entries to back up';

  @override
  String get backupError => 'Backup failed';

  @override
  String get backupPickFromDevice => 'Choose file from storage';

  @override
  String get backupLocalFiles => 'Saved in app';

  @override
  String get dateJumpTitle => 'Jump to Date';

  @override
  String get dateJumpToday => 'Today';

  @override
  String get dateJumpNoEntry => 'No entry for this date';

  @override
  String get dateJumpOpenEntry => 'Open';

  @override
  String get dateJumpWriteEntry => 'Write';

  @override
  String get reminderChannelName => 'Daily Reminder';

  @override
  String get reminderChannelDesc =>
      '10 PM reminder when today has no diary entry';

  @override
  String get reminderNotificationTitle => 'ShabNegar is waiting';

  @override
  String get reminderNotificationBody =>
      'You haven\'t written anything today. Want to record today\'s memories?';
}
```

---

#### ۶) `lib/l10n/app_localizations_fa.dart`
```dart
// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get appTitle => 'شب‌نگار';

  @override
  String get navCalendar => 'تقویم';

  @override
  String get navTimeline => 'نوشته‌ها';

  @override
  String get editMode => 'ویرایش';

  @override
  String get readMode => 'ذخیره';

  @override
  String get entryTitleHint => 'عنوان این روز...';

  @override
  String get entryBodyHint => 'خاطراتت را بنویس...';

  @override
  String get emptyEntryPrompt =>
      'هنوز برای این روز چیزی نوشته نشده. روی مداد بزن و شروع کن.';

  @override
  String get tagsLabel => 'تگ‌ها';

  @override
  String get addTagHint => 'افزودن تگ...';

  @override
  String filterByTag(String tag) {
    return 'تگ: #$tag';
  }

  @override
  String get clearFilter => 'حذف فیلتر';

  @override
  String get moodLabel => 'حال‌وهوا';

  @override
  String get moodJoyful => 'خوشحال';

  @override
  String get moodCalm => 'آرام';

  @override
  String get moodGrateful => 'قدردان';

  @override
  String get moodHopeful => 'امیدوار';

  @override
  String get moodInspired => 'الهام‌گرفته';

  @override
  String get moodExcited => 'پرذوق';

  @override
  String get moodNostalgic => 'دلتنگ';

  @override
  String get moodNeutral => 'معمولی';

  @override
  String get moodTired => 'خسته';

  @override
  String get moodAnxious => 'مضطرب';

  @override
  String get moodLonely => 'تنها';

  @override
  String get moodSad => 'غمگین';

  @override
  String get moodAngry => 'عصبانی';

  @override
  String get mediaPlayAudio => 'پخش صدا';

  @override
  String get mediaPlayVideo => 'پخش ویدیو';

  @override
  String get mediaViewImage => 'نمایش تصویر';

  @override
  String get mediaMissingFile => 'فایل مدیا در حافظه پیدا نشد';

  @override
  String get mediaInsertImage => 'عکس';

  @override
  String get mediaInsertVideo => 'ویدیو';

  @override
  String get mediaInsertAudio => 'ویس / صدا';

  @override
  String get mediaCaptureCamera => 'عکاسی با دوربین';

  @override
  String get mediaPickGallery => 'انتخاب از گالری';

  @override
  String get mediaRecordVideo => 'فیلم‌برداری';

  @override
  String get mediaRecordVoice => 'ضبط ویس';

  @override
  String get mediaImportAudio => 'آپلود فایل صوتی';

  @override
  String get recorderSave => 'افزودن ویس';

  @override
  String get backupExport => 'گرفتن بکاپ';

  @override
  String get backupRestore => 'بازیابی بکاپ';

  @override
  String get backupSuccess => 'بکاپ با موفقیت ساخته شد';

  @override
  String get restoreSuccess => 'اطلاعات با موفقیت بازیابی شد';

  @override
  String get cancel => 'انصراف';

  @override
  String get delete => 'حذف';

  @override
  String get replace => 'جایگزینی';

  @override
  String get toolbarUndo => 'بازگشت';

  @override
  String get toolbarRedo => 'انجام مجدد';

  @override
  String get toolbarBold => 'بولد';

  @override
  String get toolbarItalic => 'ایتالیک';

  @override
  String get toolbarUnderline => 'زیرخط';

  @override
  String get toolbarStrikethrough => 'خط‌خورده';

  @override
  String get toolbarInlineCode => 'کد درون‌خطی';

  @override
  String get toolbarBlockquote => 'نقل‌قول';

  @override
  String get toolbarGithubAlert => 'کادر هشدار';

  @override
  String get toolbarBulletList => 'لیست نقطه‌ای';

  @override
  String get toolbarNumberedList => 'لیست شماره‌دار';

  @override
  String get toolbarChecklist => 'چک‌لیست';

  @override
  String get toolbarInsertLink => 'درج لینک';

  @override
  String get toolbarInsertDivider => 'خط جداکننده';

  @override
  String get toolbarAlignRight => 'راست‌چین';

  @override
  String get toolbarAlignCenter => 'وسط‌چین';

  @override
  String get toolbarAlignLeft => 'چپ‌چین';

  @override
  String get alertDialogTitle => 'انتخاب کادر هشدار';

  @override
  String get alertNote => 'نکته';

  @override
  String get alertTip => 'پیشنهاد';

  @override
  String get alertImportant => 'مهم';

  @override
  String get alertWarning => 'هشدار';

  @override
  String get alertCaution => 'احتیاط';

  @override
  String get alertBodyPlaceholder => 'متن کادر را اینجا بنویسید...';

  @override
  String get linkDialogTitle => 'درج لینک';

  @override
  String get linkDisplayText => 'متن نمایشی';

  @override
  String get linkUrl => 'آدرس لینک';

  @override
  String get linkApply => 'اعمال';

  @override
  String get linkRemove => 'حذف لینک';

  @override
  String get toolbarTextColor => 'رنگ متن';

  @override
  String get colorPickerTitle => 'انتخاب رنگ متن';

  @override
  String get colorPickerReset => 'رنگ پیش‌فرض';

  @override
  String get focusModeTooltip => 'حالت تمرکز';

  @override
  String get exitFocusModeTooltip => 'خروج از حالت تمرکز';

  @override
  String get recentEditsTitle => 'آخرین ویرایش‌ها';

  @override
  String get recentEditsEmpty =>
      'هنوز یادداشتی ننوشته‌ای. روی یک روز در تقویم بزن و شروع کن.';

  @override
  String get deleteDayTitle => 'حذف این روز؟';

  @override
  String get deleteDayMessage =>
      'نوشته و تمام عکس‌ها، ویدیوها و ویس‌های این روز برای همیشه از حافظه پاک می‌شوند.';

  @override
  String get deleteDayAction => 'حذف کامل';

  @override
  String get deleteDayTooltip => 'حذف یادداشت';

  @override
  String get backupImportSuccess => 'بکاپ با موفقیت وارد و ادغام شد';

  @override
  String get alertEditTitle => 'ویرایش کادر هشدار';

  @override
  String get alertBodyHint => 'متن کادر را اینجا بنویسید...';

  @override
  String get backupSheetTitle => 'بکاپ';

  @override
  String get backupModeFullTitle => 'بکاپ کامل (متن + مدیا)';

  @override
  String get backupModeTextOnlyTitle => 'فقط متن';

  @override
  String backupDaysCount(String count) {
    return '$count روز';
  }

  @override
  String backupSavedToFolder(String path) {
    return 'ذخیره شد در: $path';
  }

  @override
  String get backupNothingToExport => 'یادداشتی برای بکاپ وجود ندارد';

  @override
  String get backupError => 'خطا در بکاپ';

  @override
  String get backupPickFromDevice => 'انتخاب فایل از حافظه';

  @override
  String get backupLocalFiles => 'بکاپ‌های ذخیره‌شده در برنامه';

  @override
  String get dateJumpTitle => 'انتخاب تاریخ';

  @override
  String get dateJumpToday => 'امروز';

  @override
  String get dateJumpNoEntry => 'برای این تاریخ یادداشتی ثبت نشده';

  @override
  String get dateJumpOpenEntry => 'مشاهده';

  @override
  String get dateJumpWriteEntry => 'نوشتن';

  @override
  String get reminderChannelName => 'یادآور روزانه';

  @override
  String get reminderChannelDesc =>
      'یادآوری ساعت ۱۰ شب در صورت ثبت نکردن خاطره امروز';

  @override
  String get reminderNotificationTitle => 'شب‌نگار منتظر توئه';

  @override
  String get reminderNotificationBody =>
      'امروز هنوز چیزی ننوشتی! می‌خوای خاطرات امروز رو ثبت کنی؟';
}
```

---

#### ۷) `lib/core/widgets/ambient_glass_backdrop.dart`
```dart
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../domain/models/mood.dart';
import '../theme/diary_palette.dart';

/// Lightweight notifier driving CustomPainter repaints directly in the paint
/// phase without triggering any Flutter widget tree `setState` rebuilds.
class _ShaderClock extends ChangeNotifier {
  double elapsedSeconds = 0.0;

  void advance(double deltaSeconds) {
    elapsedSeconds = (elapsedSeconds + deltaSeconds) % 3600.0;
    notifyListeners();
  }
}

/// Mood-driven GPU fragment shader backdrop with radial liquid shockwave
/// transitions, zero-rebuild paint-phase ticking, smart frame pacing,
/// and static zero-cost rendering when no mood is selected (`HomeScreen`).
class AmbientGlassBackdrop extends StatefulWidget {
  final DiaryMood? mood;
  final Color? moodAccent;

  /// Normalized (0..1) screen position of the tapped mood pill so the radial
  /// shockwave expands directly from the user's finger.
  final Offset? touchOrigin;

  /// Slows shader motion during Focus Mode or active keyboard typing to save
  /// battery and prevent visual distraction while writing.
  final bool isFocusMode;

  const AmbientGlassBackdrop({
    super.key,
    this.mood,
    this.moodAccent,
    this.touchOrigin,
    this.isFocusMode = false,
  });

  /// Preloads the fragment shader binary AND warms up the GPU pipeline state
  /// object (PSO) on an offscreen canvas during splash screen so the first
  /// navigation to `DiaryDetailScreen` never hitches.
  static Future<void> preload() async {
    try {
      final program = await _AmbientGlassBackdropState._loadProgram();
      final shader = program.fragmentShader();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 16, 16));

      // Populate all 24 uniform slots and force the GPU driver to compile
      // both steady and transition branches.
      for (int i = 0; i < 24; i++) {
        shader.setFloat(i, 1.0);
      }
      shader.setFloat(0, 16.0);
      shader.setFloat(1, 16.0);
      shader.setFloat(4, 1.0); // Joyful branch
      shader.setFloat(5, 8.0); // Sad branch (rain droplets)
      shader.setFloat(6, 0.5); // Mid-transition branch

      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 16, 16),
        Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 4);
      image.dispose();
      picture.dispose();
      shader.dispose();
    } catch (_) {
      // Safely ignore if shaders are unsupported on the current target.
    }
  }

  @override
  State<AmbientGlassBackdrop> createState() => _AmbientGlassBackdropState();
}

class _AmbientGlassBackdropState extends State<AmbientGlassBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static ui.FragmentProgram? _cachedProgram;
  static Future<ui.FragmentProgram>? _loadingFuture;

  static Future<ui.FragmentProgram> _loadProgram() {
    return _loadingFuture ??=
        ui.FragmentProgram.fromAsset('shaders/mood_atmosphere.frag')
            .then((program) {
      _cachedProgram = program;
      return program;
    });
  }

  ui.FragmentShader? _shader;
  final _ShaderClock _clock = _ShaderClock();
  late final Ticker _ticker;
  late final AnimationController _transitionCtrl;
  late final Listenable _painterRepaint;

  Duration _lastTick = Duration.zero;
  Duration _lastFramePaint = Duration.zero;
  bool _appActive = true;

  double _currMoodId = 0.0;
  double _prevMoodId = 0.0;
  Color? _currMoodColor;
  Color? _prevMoodColor;
  Offset _waveOrigin = const Offset(0.5, 0.18);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final initialMood = widget.mood ?? _inferMoodFromColor(widget.moodAccent);
    _currMoodId = _moodToShaderId(initialMood);
    _prevMoodId = _currMoodId;
    _currMoodColor = initialMood?.color ?? widget.moodAccent;
    _prevMoodColor = _currMoodColor;
    if (widget.touchOrigin != null) {
      _waveOrigin = widget.touchOrigin!;
    }

    _transitionCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
      value: 1.0,
    )..addStatusListener((_) => _syncTickerState());

    _painterRepaint = Listenable.merge([_clock, _transitionCtrl]);
    _ticker = createTicker(_onTick);
    _ensureShaderLoaded();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
  }

  @override
  void didUpdateWidget(covariant AmbientGlassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextMood = widget.mood ?? _inferMoodFromColor(widget.moodAccent);
    final nextId = _moodToShaderId(nextMood);
    final nextColor = nextMood?.color ?? widget.moodAccent;

    if (nextId != _currMoodId || nextColor != _currMoodColor) {
      _prevMoodId = _currMoodId;
      _prevMoodColor = _currMoodColor;
      _currMoodId = nextId;
      _currMoodColor = nextColor;
      if (widget.touchOrigin != null) {
        _waveOrigin = Offset(
          widget.touchOrigin!.dx.clamp(0.0, 1.0),
          widget.touchOrigin!.dy.clamp(0.0, 1.0),
        );
      }
      _transitionCtrl.forward(from: 0.0);
    }

    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncTickerState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _transitionCtrl.dispose();
    _clock.dispose();
    _shader?.dispose();
    super.dispose();
  }

  static double _moodToShaderId(DiaryMood? mood) {
    return switch (mood) {
      null => 0.0,
      DiaryMood.joyful => 1.0,
      DiaryMood.calm => 2.0,
      DiaryMood.grateful => 3.0,
      DiaryMood.excited => 4.0,
      DiaryMood.neutral => 5.0,
      DiaryMood.tired => 6.0,
      DiaryMood.anxious => 7.0,
      DiaryMood.sad => 8.0,
      DiaryMood.angry => 9.0,
      DiaryMood.hopeful => 10.0,
      DiaryMood.inspired => 11.0,
      DiaryMood.nostalgic => 12.0,
      DiaryMood.lonely => 13.0,
    };
  }

  static DiaryMood? _inferMoodFromColor(Color? color) {
    if (color == null) return null;
    for (final m in DiaryMood.values) {
      if (m.color == color) return m;
    }
    return null;
  }

  Future<void> _ensureShaderLoaded() async {
    if (_cachedProgram != null) {
      _shader = _cachedProgram!.fragmentShader();
      _syncTickerState();
      return;
    }
    try {
      final program = await _loadProgram();
      if (!mounted) return;
      setState(() {
        _shader = program.fragmentShader();
      });
      _syncTickerState();
    } catch (_) {
      // Fallback CustomPainter remains active if shaders are unavailable.
    }
  }

  bool get _hasActiveMoodScene =>
      _currMoodId > 0.5 || _transitionCtrl.isAnimating;

  void _syncTickerState() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Only tick the GPU shader when a mood is active or transitioning.
    // On HomeScreen (no mood), 0 shader ticks run so scrolling is 120Hz.
    final shouldRun = _shader != null &&
        _appActive &&
        tickerEnabled &&
        !reduceMotion &&
        _hasActiveMoodScene;

    if (shouldRun && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _lastFramePaint = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      _lastFramePaint = elapsed;
      return;
    }

    // During radial shockwave transition run at full display refresh rate;
    // during steady ambient animation cap to ~40 FPS (25ms) for low power draw.
    final isTransitioning = _transitionCtrl.isAnimating;
    if (!isTransitioning && (elapsed - _lastFramePaint).inMilliseconds < 25) {
      return;
    }

    final rawDt = (elapsed - _lastFramePaint).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    _lastFramePaint = elapsed;
    final clampedDt = rawDt.clamp(0.0, 0.06);

    final keyboardOpen =
        mounted && MediaQuery.viewInsetsOf(context).bottom > 80.0;
    final timeScale = (widget.isFocusMode || keyboardOpen) ? 0.25 : 1.0;

    // Advances clock & repaints CustomPainter directly without widget setState!
    _clock.advance(clampedDt * timeScale);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currPrimary = _currMoodColor ?? p.accent;
    final prevPrimary = _prevMoodColor ?? p.accent;
    final activeShader = _shader;

    // Use the GPU mood shader whenever a mood is active or transitioning.
    if (activeShader != null && _hasActiveMoodScene) {
      return RepaintBoundary(
        child: CustomPaint(
          painter: _MoodShaderPainter(
            repaint: _painterRepaint,
            shader: activeShader,
            clock: _clock,
            transition: _transitionCtrl,
            isLight: p.isLight,
            currMoodId: _currMoodId,
            prevMoodId: _prevMoodId,
            touchOrigin: _waveOrigin,
            baseTop: p.background,
            baseBottom: p.backgroundGradientEnd,
            currPrimary: currPrimary,
            prevPrimary: prevPrimary,
            defaultSecondary: p.accentSecondary,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    // Ultra-fast static cached backdrop for HomeScreen and untinted default state.
    final hasMood = _currMoodColor != null;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AuroraMeshPainter(
          isLight: p.isLight,
          hasMood: hasMood,
          baseTop: p.background,
          baseBottom: p.backgroundGradientEnd,
          primary: currPrimary,
          defaultSecondary: p.accentSecondary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _MoodShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final _ShaderClock clock;
  final Animation<double> transition;
  final bool isLight;
  final double currMoodId;
  final double prevMoodId;
  final Offset touchOrigin;
  final Color baseTop;
  final Color baseBottom;
  final Color currPrimary;
  final Color prevPrimary;
  final Color defaultSecondary;

  const _MoodShaderPainter({
    required Listenable repaint,
    required this.shader,
    required this.clock,
    required this.transition,
    required this.isLight,
    required this.currMoodId,
    required this.prevMoodId,
    required this.touchOrigin,
    required this.baseTop,
    required this.baseBottom,
    required this.currPrimary,
    required this.prevPrimary,
    required this.defaultSecondary,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, clock.elapsedSeconds);
    shader.setFloat(3, isLight ? 1.0 : 0.0);
    shader.setFloat(4, currMoodId);
    shader.setFloat(5, prevMoodId);
    shader.setFloat(6, transition.value);
    shader.setFloat(7, touchOrigin.dx);
    shader.setFloat(8, touchOrigin.dy);
    shader.setFloat(9, baseTop.r);
    shader.setFloat(10, baseTop.g);
    shader.setFloat(11, baseTop.b);
    shader.setFloat(12, baseBottom.r);
    shader.setFloat(13, baseBottom.g);
    shader.setFloat(14, baseBottom.b);
    shader.setFloat(15, currPrimary.r);
    shader.setFloat(16, currPrimary.g);
    shader.setFloat(17, currPrimary.b);
    shader.setFloat(18, prevPrimary.r);
    shader.setFloat(19, prevPrimary.g);
    shader.setFloat(20, prevPrimary.b);
    shader.setFloat(21, defaultSecondary.r);
    shader.setFloat(22, defaultSecondary.g);
    shader.setFloat(23, defaultSecondary.b);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _MoodShaderPainter old) {
    return old.currMoodId != currMoodId ||
        old.prevMoodId != prevMoodId ||
        old.isLight != isLight ||
        old.currPrimary != currPrimary;
  }
}

class _AuroraMeshPainter extends CustomPainter {
  final bool isLight;
  final bool hasMood;
  final Color baseTop;
  final Color baseBottom;
  final Color primary;
  final Color defaultSecondary;

  const _AuroraMeshPainter({
    required this.isLight,
    required this.hasMood,
    required this.baseTop,
    required this.baseBottom,
    required this.primary,
    required this.defaultSecondary,
  });

  Color _shiftHue(
    Color color,
    double degrees, {
    double? saturation,
    double? lightness,
  }) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withHue((hsl.hue + degrees) % 360)
        .withSaturation((saturation ?? hsl.saturation).clamp(0.0, 1.0))
        .withLightness((lightness ?? hsl.lightness).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final primaryHsl = HSLColor.fromColor(primary);
    final isDarkObsidianMood = hasMood && primaryHsl.lightness < 0.26;

    if (isDarkObsidianMood) {
      _paintObsidianMood(canvas, size, rect);
      return;
    }

    final secondary = hasMood
        ? _shiftHue(
            primary,
            26,
            saturation: (primaryHsl.saturation + 0.08).clamp(0.55, 1.0),
            lightness: isLight ? 0.56 : 0.46,
          )
        : defaultSecondary;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(baseTop, primary, isLight ? 0.16 : 0.22)!,
          Color.lerp(baseBottom, primary, isLight ? 0.08 : 0.12)!,
          Color.lerp(baseBottom, secondary, isLight ? 0.18 : 0.24)!,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final warmHighlight = _shiftHue(
      primary,
      36,
      saturation: isLight ? 0.90 : 0.94,
      lightness: isLight ? 0.62 : 0.54,
    );
    final coolHighlight = _shiftHue(
      secondary,
      -34,
      saturation: isLight ? 0.88 : 0.92,
      lightness: isLight ? 0.58 : 0.50,
    );

    _drawOrb(
      canvas,
      center: Offset(size.width * 0.88, size.height * 0.10),
      radius: size.width * 0.82,
      color: primary,
      opacity: isLight ? 0.54 : 0.62,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.08, size.height * 0.36),
      radius: size.width * 0.76,
      color: secondary,
      opacity: isLight ? 0.44 : 0.52,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.86, size.height * 0.64),
      radius: size.width * 0.70,
      color: warmHighlight,
      opacity: isLight ? 0.40 : 0.46,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.22, size.height * 0.90),
      radius: size.width * 0.84,
      color: coolHighlight,
      opacity: isLight ? 0.44 : 0.52,
    );

    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.16,
      yControlFactor: 0.34,
      yEndFactor: 0.24,
      strokeWidth: size.width * 0.24,
      colors: [
        primary.withValues(alpha: 0.0),
        primary.withValues(alpha: isLight ? 0.24 : 0.28),
        warmHighlight.withValues(alpha: isLight ? 0.20 : 0.24),
        warmHighlight.withValues(alpha: 0.0),
      ],
    );
    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.74,
      yControlFactor: 0.54,
      yEndFactor: 0.82,
      strokeWidth: size.width * 0.28,
      colors: [
        coolHighlight.withValues(alpha: 0.0),
        secondary.withValues(alpha: isLight ? 0.20 : 0.24),
        coolHighlight.withValues(alpha: isLight ? 0.22 : 0.24),
        coolHighlight.withValues(alpha: 0.0),
      ],
    );

    _drawSpecularArcs(canvas, size, rect, primary);
  }

  void _paintObsidianMood(Canvas canvas, Size size, Rect rect) {
    final deepTop = isLight
        ? Color.lerp(const Color(0xFFD5DAE3), primary, 0.38)!
        : Color.lerp(const Color(0xFF040507), primary, 0.45)!;
    final deepMid = isLight
        ? Color.lerp(const Color(0xFFC4CBD8), primary, 0.46)!
        : const Color(0xFF07090E);
    final deepBottom = isLight
        ? Color.lerp(const Color(0xFFB3BCCB), primary, 0.55)!
        : Color.lerp(const Color(0xFF030406), primary, 0.30)!;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [deepTop, deepMid, deepBottom],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final smoke = isLight ? primary : const Color(0xFF282E3D);
    final shadow = isLight ? const Color(0xFF0E1117) : const Color(0xFF000000);
    final ash = isLight ? const Color(0xFF3E4658) : const Color(0xFF3B4254);

    _drawOrb(
      canvas,
      center: Offset(size.width * 0.86, size.height * 0.12),
      radius: size.width * 0.84,
      color: smoke,
      opacity: isLight ? 0.52 : 0.42,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.10, size.height * 0.42),
      radius: size.width * 0.78,
      color: shadow,
      opacity: isLight ? 0.36 : 0.65,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.78, size.height * 0.74),
      radius: size.width * 0.72,
      color: ash,
      opacity: isLight ? 0.30 : 0.24,
    );

    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.20,
      yControlFactor: 0.36,
      yEndFactor: 0.26,
      strokeWidth: size.width * 0.24,
      colors: [
        ash.withValues(alpha: 0.0),
        ash.withValues(alpha: isLight ? 0.18 : 0.16),
        smoke.withValues(alpha: isLight ? 0.22 : 0.18),
        smoke.withValues(alpha: 0.0),
      ],
    );

    _drawSpecularArcs(canvas, size, rect, ash);
  }

  void _drawSpecularArcs(Canvas canvas, Size size, Rect rect, Color tone) {
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Colors.white.withValues(alpha: isLight ? 0.40 : 0.14),
          tone.withValues(alpha: isLight ? 0.20 : 0.22),
          Colors.transparent,
        ],
      ).createShader(rect);

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.92, size.height * 0.14),
        radius: size.width * 0.56,
      ),
      math.pi * 0.55,
      math.pi * 0.75,
      false,
      arcPaint,
    );

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.08, size.height * 0.78),
        radius: size.width * 0.62,
      ),
      -math.pi * 0.45,
      math.pi * 0.70,
      false,
      arcPaint,
    );
  }

  void _drawOrb(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required double opacity,
  }) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: opacity * 0.42),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, paint);
  }

  void _drawAuroraRibbon(
    Canvas canvas, {
    required Size size,
    required double yStartFactor,
    required double yControlFactor,
    required double yEndFactor,
    required double strokeWidth,
    required List<Color> colors,
  }) {
    final path = Path()
      ..moveTo(-size.width * 0.15, size.height * yStartFactor)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * yControlFactor,
        size.width * 1.15,
        size.height * yEndFactor,
      );

    final shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: colors,
      stops: const [0.0, 0.35, 0.70, 1.0],
    ).createShader(Offset.zero & size);

    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 1.35
      ..strokeCap = StrokeCap.round
      ..shader = shader;

    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.65
      ..strokeCap = StrokeCap.round
      ..shader = shader;

    canvas.drawPath(path, outerPaint);
    canvas.drawPath(path, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _AuroraMeshPainter old) {
    return old.isLight != isLight ||
        old.hasMood != hasMood ||
        old.baseTop != baseTop ||
        old.baseBottom != baseBottom ||
        old.primary != primary ||
        old.defaultSecondary != defaultSecondary;
  }
}
```

---

#### ۸) `shaders/mood_atmosphere.frag`


---

#### ۹) `lib/features/editor/diary_editor_toolbar.dart`
