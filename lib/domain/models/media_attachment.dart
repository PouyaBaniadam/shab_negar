enum MediaType {
  image('image'),
  video('video'),
  audio('audio');

  final String key;
  const MediaType(this.key);

  static MediaType fromKey(String key) {
    return MediaType.values.firstWhere(
          (e) => e.key == key,
      orElse: () => MediaType.image,
    );
  }
}

class MediaAttachment {
  final String id;
  final String entryDateKey;
  final MediaType type;
  /// Stored relative to diary_vault root (e.g., "media/audio/<uuid>.m4a")
  final String relativePath;
  final String title;
  final int? durationMs;
  final DateTime createdAt;

  const MediaAttachment({
    required this.id,
    required this.entryDateKey,
    required this.type,
    required this.relativePath,
    required this.title,
    this.durationMs,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'entry_date_key': entryDateKey,
    'type': type.key,
    'relative_path': relativePath,
    'title': title,
    'duration_ms': durationMs,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory MediaAttachment.fromMap(Map<String, Object?> map) {
    return MediaAttachment(
      id: map['id'] as String,
      entryDateKey: map['entry_date_key'] as String,
      type: MediaType.fromKey(map['type'] as String),
      relativePath: map['relative_path'] as String,
      title: (map['title'] as String?) ?? '',
      durationMs: map['duration_ms'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}