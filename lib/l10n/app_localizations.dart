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
    Locale('fa'),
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

  /// No description provided for @backupInvalidFile.
  ///
  /// In en, this message translates to:
  /// **'Invalid file. Please choose a .shabnegar backup file.'**
  String get backupInvalidFile;

  /// No description provided for @downloadsOtherPlatformsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Other platforms'**
  String get downloadsOtherPlatformsTooltip;

  /// No description provided for @downloadsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Get ShabNegar Elsewhere'**
  String get downloadsSheetTitle;

  /// No description provided for @downloadsSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Official builds via GitHub Releases'**
  String get downloadsSheetSubtitle;

  /// No description provided for @downloadsAndroidSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Direct installer'**
  String get downloadsAndroidSubtitle;

  /// No description provided for @downloadsLinuxSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ubuntu / Debian installer'**
  String get downloadsLinuxSubtitle;

  /// No description provided for @downloadsWindowsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Windows installer'**
  String get downloadsWindowsSubtitle;

  /// No description provided for @downloadsCurrentDevice.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get downloadsCurrentDevice;

  /// No description provided for @downloadsCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get downloadsCopyLink;

  /// No description provided for @downloadsLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Download link copied'**
  String get downloadsLinkCopied;

  /// No description provided for @searchEntriesHint.
  ///
  /// In en, this message translates to:
  /// **'Search entries...'**
  String get searchEntriesHint;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No entries match your search'**
  String get searchNoResults;

  /// No description provided for @todayCardOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Today'**
  String get todayCardOpen;

  /// No description provided for @todayCardWrite.
  ///
  /// In en, this message translates to:
  /// **'Write Today'**
  String get todayCardWrite;

  /// No description provided for @monthlyMoodTitle.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get monthlyMoodTitle;

  /// No description provided for @monthlyMoodEmpty.
  ///
  /// In en, this message translates to:
  /// **'No entries logged in this month yet.'**
  String get monthlyMoodEmpty;

  /// No description provided for @tagsExploreAll.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get tagsExploreAll;

  /// No description provided for @downloadsGithubRepo.
  ///
  /// In en, this message translates to:
  /// **'Source Code'**
  String get downloadsGithubRepo;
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
    'that was used.',
  );
}
