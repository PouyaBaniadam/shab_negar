import '../models/diary_entry.dart';
import '../models/media_attachment.dart';
import '../models/mood.dart';

abstract interface class IDiaryRepository {
  Future<DiaryEntry?> getEntry(String dateKey);
  Future<void> saveEntry(DiaryEntry entry);
  Future<void> deleteEntry(String dateKey);

  /// Returns a map of dateKey -> Mood for fast calendar dot rendering.
  Future<Map<String, DiaryMood?>> getMonthEntryIndicators(
    String startDateKey,
    String endDateKey,
  );

  Future<List<DiaryEntry>> getAllEntries({String? tagFilter, int? limit});
  Future<List<MediaAttachment>> getMediaForEntry(String entryDateKey);
  Future<void> deleteMediaByIds(List<String> ids);
  Future<List<String>> getAllTags();

  Future<void> saveMedia(MediaAttachment attachment);
  Future<MediaAttachment?> getMediaById(String id);
  Future<void> deleteMedia(String id);
}
