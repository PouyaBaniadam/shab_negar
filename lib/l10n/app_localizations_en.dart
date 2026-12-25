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

  @override
  String get backupInvalidFile =>
      'Invalid file. Please choose a .shabnegar backup file.';

  @override
  String get downloadsOtherPlatformsTooltip => 'Other platforms';

  @override
  String get downloadsSheetTitle => 'Get ShabNegar Elsewhere';

  @override
  String get downloadsSheetSubtitle => 'Official builds via GitHub Releases';

  @override
  String get downloadsAndroidSubtitle => 'Direct installer';

  @override
  String get downloadsLinuxSubtitle => 'Ubuntu / Debian installer';

  @override
  String get downloadsWindowsSubtitle => 'Windows installer';

  @override
  String get downloadsCurrentDevice => 'Current';

  @override
  String get downloadsCopyLink => 'Copy link';

  @override
  String get downloadsLinkCopied => 'Download link copied';

  @override
  String get searchEntriesHint => 'Search entries...';

  @override
  String get searchNoResults => 'No entries match your search';

  @override
  String get todayCardOpen => 'Open Today';

  @override
  String get todayCardWrite => 'Write Today';

  @override
  String get monthlyMoodTitle => 'This Month';

  @override
  String get monthlyMoodEmpty => 'No entries logged in this month yet.';

  @override
  String get tagsExploreAll => 'Explore';

  @override
  String get downloadsGithubRepo => 'Source Code';
}
