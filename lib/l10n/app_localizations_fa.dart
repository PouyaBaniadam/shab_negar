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

  @override
  String get backupInvalidFile =>
      'فایل انتخاب‌شده معتبر نیست. لطفاً فقط فایل بک‌آپ .shabnegar انتخاب کنید.';

  @override
  String get downloadsOtherPlatformsTooltip => 'دانلود برای سایر پلتفرم‌ها';

  @override
  String get downloadsSheetTitle => 'دانلود برای سایر پلتفرم‌ها';

  @override
  String get downloadsSheetSubtitle => 'انتشار رسمی از GitHub Releases';

  @override
  String get downloadsAndroidSubtitle => 'نصاب مستقیم';

  @override
  String get downloadsLinuxSubtitle => 'نصاب اوبونتو / دبیان';

  @override
  String get downloadsWindowsSubtitle => 'نصاب استاندارد';

  @override
  String get downloadsCurrentDevice => 'دستگاه فعلی';

  @override
  String get downloadsCopyLink => 'کپی لینک';

  @override
  String get downloadsLinkCopied => 'لینک دانلود کپی شد';

  @override
  String get searchEntriesHint => 'جستجو در خاطرات...';

  @override
  String get searchNoResults => 'یادداشتی مطابق جستجو پیدا نشد';

  @override
  String get todayCardOpen => 'ادامه یادداشت امروز';

  @override
  String get todayCardWrite => 'نوشتن خاطره امروز';

  @override
  String get monthlyMoodTitle => 'حال‌وهوای این ماه';

  @override
  String get monthlyMoodEmpty => 'هنوز برای این ماه یادداشتی ثبت نشده.';

  @override
  String get tagsExploreAll => 'مرور همه';

  @override
  String get downloadsGithubRepo => 'سورس کد';
}
