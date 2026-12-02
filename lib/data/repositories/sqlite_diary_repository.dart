import 'package:sqflite/sqflite.dart';
import '../../domain/models/diary_entry.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/models/mood.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../local/database_helper.dart';

class SqliteDiaryRepository implements IDiaryRepository {
  static const int maxTagsPerEntry = 5;

  final DatabaseHelper _dbHelper;

  SqliteDiaryRepository(this._dbHelper);

  @override
  Future<DiaryEntry?> getEntry(String dateKey) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'entries',
      where: 'date_key = ?',
      whereArgs: [dateKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final tags = await _getTagsForEntry(db, dateKey);
    return _mapRowToEntry(rows.first, tags);
  }

  @override
  Future<void> saveEntry(DiaryEntry entry) async {
    final db = await _dbHelper.database;
    final normalizedTags = entry.tags
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .take(maxTagsPerEntry)
        .toList();

    await db.transaction((txn) async {
      await txn.insert(
        'entries',
        {
          'date_key': entry.dateKey,
          'title': entry.title,
          'markdown_content': entry.markdownContent,
          'mood': entry.mood?.key,
          'created_at': entry.createdAt.millisecondsSinceEpoch,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'entry_tags',
        where: 'entry_date_key = ?',
        whereArgs: [entry.dateKey],
      );

      for (final tagName in normalizedTags) {
        await txn.insert(
          'tags',
          {'name': tagName},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        final tagRow = await txn.query(
          'tags',
          columns: ['id'],
          where: 'name = ?',
          whereArgs: [tagName],
          limit: 1,
        );
        if (tagRow.isNotEmpty) {
          await txn.insert(
            'entry_tags',
            {
              'entry_date_key': entry.dateKey,
              'tag_id': tagRow.first['id'],
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });
  }

  @override
  Future<void> deleteEntry(String dateKey) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.delete(
        'media_files',
        where: 'entry_date_key = ?',
        whereArgs: [dateKey],
      );
      await txn.delete(
        'entry_tags',
        where: 'entry_date_key = ?',
        whereArgs: [dateKey],
      );
      await txn.delete(
        'entries',
        where: 'date_key = ?',
        whereArgs: [dateKey],
      );
    });
  }

  @override
  Future<List<MediaAttachment>> getMediaForEntry(String entryDateKey) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'media_files',
      where: 'entry_date_key = ?',
      whereArgs: [entryDateKey],
    );
    return rows.map(MediaAttachment.fromMap).toList();
  }

  @override
  Future<void> deleteMediaByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await _dbHelper.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(
      'media_files',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  @override
  Future<Map<String, DiaryMood?>> getMonthEntryIndicators(
    String startDateKey,
    String endDateKey,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'entries',
      columns: ['date_key', 'mood'],
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startDateKey, endDateKey],
    );
    return {
      for (final r in rows)
        r['date_key'] as String: DiaryMood.fromKey(r['mood'] as String?),
    };
  }

  @override
  Future<List<DiaryEntry>> getAllEntries({
    String? tagFilter,
    int? limit,
  }) async {
    final db = await _dbHelper.database;
    final List<Map<String, Object?>> rows;

    if (tagFilter != null && tagFilter.isNotEmpty) {
      rows = await db.rawQuery(
        '''
        SELECT e.* FROM entries e
        INNER JOIN entry_tags et ON e.date_key = et.entry_date_key
        INNER JOIN tags t ON et.tag_id = t.id
        WHERE t.name = ?
        ORDER BY e.updated_at DESC
        ${limit != null ? 'LIMIT $limit' : ''}
        ''',
        [tagFilter],
      );
    } else {
      rows = await db.query(
        'entries',
        orderBy: 'updated_at DESC',
        limit: limit,
      );
    }

    if (rows.isEmpty) return const [];

    final dateKeys = rows.map((r) => r['date_key'] as String).toList();
    final tagsByDateKey = await _getTagsForEntriesBatch(db, dateKeys);

    return [
      for (final row in rows)
        _mapRowToEntry(
          row,
          tagsByDateKey[row['date_key'] as String] ?? const [],
        ),
    ];
  }

  @override
  Future<List<String>> getAllTags() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT t.name FROM tags t
      INNER JOIN entry_tags et ON t.id = et.tag_id
      ORDER BY t.name ASC
    ''');
    return rows.map((r) => r['name'] as String).toList();
  }

  @override
  Future<void> saveMedia(MediaAttachment attachment) async {
    final db = await _dbHelper.database;
    await db.insert(
      'media_files',
      attachment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<MediaAttachment?> getMediaById(String id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'media_files',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MediaAttachment.fromMap(rows.first);
  }

  @override
  Future<void> deleteMedia(String id) async {
    final db = await _dbHelper.database;
    await db.delete('media_files', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<String>> _getTagsForEntry(Database db, String dateKey) async {
    final rows = await db.rawQuery('''
      SELECT t.name FROM tags t
      INNER JOIN entry_tags et ON t.id = et.tag_id
      WHERE et.entry_date_key = ?
      ORDER BY t.name ASC
    ''', [dateKey]);
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<Map<String, List<String>>> _getTagsForEntriesBatch(
    Database db,
    List<String> dateKeys,
  ) async {
    if (dateKeys.isEmpty) return const {};
    final placeholders = List.filled(dateKeys.length, '?').join(',');
    final rows = await db.rawQuery('''
      SELECT et.entry_date_key, t.name
      FROM tags t
      INNER JOIN entry_tags et ON t.id = et.tag_id
      WHERE et.entry_date_key IN ($placeholders)
      ORDER BY t.name ASC
    ''', dateKeys);

    final map = <String, List<String>>{};
    for (final row in rows) {
      final key = row['entry_date_key'] as String;
      final tag = row['name'] as String;
      (map[key] ??= <String>[]).add(tag);
    }
    return map;
  }

  DiaryEntry _mapRowToEntry(Map<String, Object?> row, List<String> tags) {
    return DiaryEntry(
      dateKey: row['date_key'] as String,
      title: row['title'] as String,
      markdownContent: row['markdown_content'] as String,
      mood: DiaryMood.fromKey(row['mood'] as String?),
      tags: tags,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }
}
