import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persists user preferences (language, theme brightness, last backup time)
/// locally without requiring extra native plugins.
class AppPreferencesService {
  static const String _fileName = 'shab_negar_prefs.json';

  Locale _locale = const Locale('fa');
  Brightness _brightness = Brightness.dark;
  DateTime? _lastBackupAt;

  Locale get locale => _locale;
  Brightness get brightness => _brightness;
  DateTime? get lastBackupAt => _lastBackupAt;

  Future<File> _getFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, _fileName));
  }

  Future<void> load() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return;

      final localeCode = map['locale']?.toString();
      if (localeCode == 'en' || localeCode == 'fa') {
        _locale = Locale(localeCode!);
      }

      final themeStr = map['theme']?.toString();
      if (themeStr == 'light') {
        _brightness = Brightness.light;
      } else if (themeStr == 'dark') {
        _brightness = Brightness.dark;
      }

      final backupMs = map['lastBackupAt'];
      if (backupMs is int && backupMs > 0) {
        _lastBackupAt = DateTime.fromMillisecondsSinceEpoch(backupMs);
      }
    } catch (_) {
      // Fall back safely to defaults on corrupt or unreadable prefs.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _getFile();
      await file.writeAsString(
        jsonEncode({
          'locale': _locale.languageCode,
          'theme': _brightness == Brightness.light ? 'light' : 'dark',
          'lastBackupAt': _lastBackupAt?.millisecondsSinceEpoch,
        }),
        flush: true,
      );
    } catch (_) {}
  }

  Future<void> setLocale(Locale locale) async {
    _locale = locale;
    await _save();
  }

  Future<void> setBrightness(Brightness brightness) async {
    _brightness = brightness;
    await _save();
  }

  Future<void> setLastBackupAt(DateTime timestamp) async {
    _lastBackupAt = timestamp;
    await _save();
  }
}
