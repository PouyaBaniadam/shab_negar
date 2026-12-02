import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../features/markdown/diary_media_syntax.dart';
import '../local/database_helper.dart';

/// Handles all binary media acquisition (camera, gallery, audio recorder/files)
/// and stores immutable copies inside the private local vault with relative paths.
class MediaVaultService {
  final DatabaseHelper _dbHelper;
  final IDiaryRepository _repository;
  final ImagePicker _imagePicker = ImagePicker();
  final Uuid _uuid = const Uuid();

  MediaVaultService(this._dbHelper, this._repository);

  /// Generates a clean, language-neutral timestamp title: "YYYY-MM-DD HH:mm:ss".
  static String formatTimestampTitle([DateTime? dateTime]) {
    final now = dateTime ?? DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm:$ss';
  }

  /// Replaces temporary cache prefixes (`scaled_`, `image_picker_`, UUIDs)
  /// with a clean `YYYY-MM-DD HH:mm:ss` timestamp.
  static String resolveCleanTitle(String? rawFileName) {
    if (rawFileName == null || rawFileName.trim().isEmpty) {
      return formatTimestampTitle();
    }
    final base = p.basenameWithoutExtension(rawFileName).trim();
    final lower = base.toLowerCase();

    final isTempCacheName = lower.startsWith('scaled_') ||
        lower.startsWith('image_picker') ||
        lower.startsWith('rn_image_picker') ||
        lower.startsWith('trim.') ||
        lower.startsWith(' img_') ||
        lower.startsWith('img_') ||
        lower.startsWith('vid_') ||
        lower.startsWith('pxl_') ||
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-').hasMatch(lower) ||
        RegExp(r'^\d{8}_\d{6}').hasMatch(lower);

    if (isTempCacheName || base.isEmpty) {
      return formatTimestampTitle();
    }
    return base;
  }

  Future<File> resolveFile(String relativePath) async {
    final vault = await _dbHelper.getVaultDirectory();
    return File(p.join(vault.path, relativePath));
  }

  Future<Directory> _mediaSubDir(MediaType type) async {
    final vault = await _dbHelper.getVaultDirectory();
    final dir = Directory(p.join(vault.path, 'media', type.key));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<MediaAttachment?> captureOrPickImage({
    required String entryDateKey,
    required ImageSource source,
  }) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 88,
    );
    if (picked == null) return null;
    return importFile(
      sourceFile: File(picked.path),
      entryDateKey: entryDateKey,
      type: MediaType.image,
      title: formatTimestampTitle(),
    );
  }

  Future<MediaAttachment?> captureOrPickVideo({
    required String entryDateKey,
    required ImageSource source,
  }) async {
    final picked = await _imagePicker.pickVideo(source: source);
    if (picked == null) return null;
    return importFile(
      sourceFile: File(picked.path),
      entryDateKey: entryDateKey,
      type: MediaType.video,
      title: formatTimestampTitle(),
    );
  }

  Future<MediaAttachment?> pickAudioFromDevice({
    required String entryDateKey,
  }) async {
    final result = await FilePicker.pickFiles(type: FileType.audio);
    if (result.isEmpty) return null;
    final picked = result.first;
    final path = picked.path;
    if (path == null) return null;
    return importFile(
      sourceFile: File(path),
      entryDateKey: entryDateKey,
      type: MediaType.audio,
      title: resolveCleanTitle(picked.name),
    );
  }

  /// Generates a target vault path directly for the voice recorder.
  Future<({String id, String relativePath, String fullPath})>
      prepareAudioRecordingTarget() async {
    final id = _uuid.v4();
    final dir = await _mediaSubDir(MediaType.audio);
    final fileName = '$id.m4a';
    final fullPath = p.join(dir.path, fileName);
    final relativePath = p.join('media', MediaType.audio.key, fileName);
    return (id: id, relativePath: relativePath, fullPath: fullPath);
  }

  Future<MediaAttachment> registerRecordedAudio({
    required String id,
    required String entryDateKey,
    required String relativePath,
    required String title,
    int? durationMs,
  }) async {
    final cleanTitle =
        title.trim().isEmpty ? formatTimestampTitle() : title.trim();
    final attachment = MediaAttachment(
      id: id,
      entryDateKey: entryDateKey,
      type: MediaType.audio,
      relativePath: relativePath,
      title: cleanTitle,
      durationMs: durationMs,
      createdAt: DateTime.now(),
    );
    await _repository.saveMedia(attachment);
    return attachment;
  }

  Future<MediaAttachment> importFile({
    required File sourceFile,
    required String entryDateKey,
    required MediaType type,
    String? title,
    int? durationMs,
  }) async {
    final id = _uuid.v4();
    final ext = p.extension(sourceFile.path).isEmpty
        ? _defaultExtension(type)
        : p.extension(sourceFile.path);
    final dir = await _mediaSubDir(type);
    final fileName = '$id$ext';
    final destFile = File(p.join(dir.path, fileName));

    await sourceFile.copy(destFile.path);

    final relativePath = p.join('media', type.key, fileName);
    final resolvedTitle = (title == null || title.trim().isEmpty)
        ? formatTimestampTitle()
        : resolveCleanTitle(title);

    final attachment = MediaAttachment(
      id: id,
      entryDateKey: entryDateKey,
      type: type,
      relativePath: relativePath,
      title: resolvedTitle,
      durationMs: durationMs,
      createdAt: DateTime.now(),
    );
    await _repository.saveMedia(attachment);
    return attachment;
  }

  Future<void> _deletePhysicalFiles(List<MediaAttachment> attachments) async {
    for (final item in attachments) {
      try {
        final file = await resolveFile(item.relativePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Ignore already-missing files on disk.
      }
    }
  }

  /// Removes any media files & DB rows belonging to [entryDateKey] that are
  /// no longer referenced inside [markdownContent] (deleted or replaced).
  Future<void> cleanupUnusedMediaForEntry({
    required String entryDateKey,
    required String markdownContent,
  }) async {
    final existing = await _repository.getMediaForEntry(entryDateKey);
    if (existing.isEmpty) return;

    final referencedIds = DiaryMediaToken.extractIds(markdownContent);
    final orphans =
        existing.where((att) => !referencedIds.contains(att.id)).toList();

    if (orphans.isEmpty) return;

    await _deletePhysicalFiles(orphans);
    await _repository.deleteMediaByIds(orphans.map((e) => e.id).toList());
  }

  /// Permanently deletes a diary day along with all its physical media files.
  Future<void> deleteEntryAndAllMedia(String dateKey) async {
    final attachments = await _repository.getMediaForEntry(dateKey);
    await _deletePhysicalFiles(attachments);
    await _repository.deleteEntry(dateKey);
  }

  String _defaultExtension(MediaType type) => switch (type) {
        MediaType.image => '.jpg',
        MediaType.video => '.mp4',
        MediaType.audio => '.m4a',
      };
}
