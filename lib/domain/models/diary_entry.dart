import 'mood.dart';

class DiaryEntry {
  final String dateKey;
  final String title;
  final String markdownContent;
  final DiaryMood? mood;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DiaryEntry({
    required this.dateKey,
    required this.title,
    required this.markdownContent,
    this.mood,
    this.tags = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory DiaryEntry.empty(String dateKey) {
    final now = DateTime.now();
    return DiaryEntry(
      dateKey: dateKey,
      title: '',
      markdownContent: '',
      mood: null,
      tags: const [],
      createdAt: now,
      updatedAt: now,
    );
  }

  bool get isBlank =>
      title.trim().isEmpty && markdownContent.trim().isEmpty && mood == null;

  DiaryEntry copyWith({
    String? title,
    String? markdownContent,
    DiaryMood? mood,
    bool clearMood = false,
    List<String>? tags,
    DateTime? updatedAt,
  }) {
    return DiaryEntry(
      dateKey: dateKey,
      title: title ?? this.title,
      markdownContent: markdownContent ?? this.markdownContent,
      mood: clearMood ? null : (mood ?? this.mood),
      tags: tags ?? this.tags,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}