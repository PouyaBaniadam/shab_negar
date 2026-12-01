import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static const String vaultFolderName = 'diary_vault';
  static const String dbFileName = 'diary_vault.db';

  Database? _db;

  Future<Directory> getVaultDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final vault = Directory(p.join(docs.path, vaultFolderName));
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  Future<String> getDatabasePath() async {
    final vault = await getVaultDirectory();
    return p.join(vault.path, dbFileName);
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = await getDatabasePath();
    _db = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE entries (
            date_key TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            markdown_content TEXT NOT NULL,
            mood TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE tags (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE
          )
        ''');

        await db.execute('''
          CREATE TABLE entry_tags (
            entry_date_key TEXT NOT NULL,
            tag_id INTEGER NOT NULL,
            PRIMARY KEY (entry_date_key, tag_id),
            FOREIGN KEY (entry_date_key) REFERENCES entries(date_key) ON DELETE CASCADE,
            FOREIGN KEY (tag_id) REFERENCES tags(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE media_files (
            id TEXT PRIMARY KEY,
            entry_date_key TEXT NOT NULL,
            type TEXT NOT NULL,
            relative_path TEXT NOT NULL,
            title TEXT NOT NULL,
            duration_ms INTEGER,
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_entry_tags_tag ON entry_tags(tag_id)',
        );
        await db.execute(
          'CREATE INDEX idx_media_entry ON media_files(entry_date_key)',
        );
      },
    );
    return _db!;
  }

  /// Must be called before full backup restore so file handles are released.
  Future<void> closeDatabase() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}