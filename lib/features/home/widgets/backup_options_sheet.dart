import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/diary_palette.dart';
import '../../../core/utils/jalali_calendar_helper.dart';
import '../../../core/widgets/liquid_glass_surface.dart';
import '../../../data/services/backup_service.dart';
import '../../../l10n/l10n_extension.dart';

String _formatBackupSize(int bytes, {required bool isPersian}) {
  String raw;
  if (bytes < 1024) {
    raw = '$bytes B';
  } else if (bytes < 1024 * 1024) {
    raw = '${(bytes / 1024).toStringAsFixed(0)} KB';
  } else if (bytes < 1024 * 1024 * 1024) {
    raw = '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  } else {
    raw = '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
  return isPersian ? DiaryDateKey.toPersianDigits(raw) : raw;
}

/// Minimal 2-option Backup Sheet: Full (Text + Media) or Text Only.
class BackupOptionsSheet extends StatefulWidget {
  final BackupService backupService;

  const BackupOptionsSheet({
    super.key,
    required this.backupService,
  });

  static Future<BackupMode?> show(
    BuildContext context, {
    required BackupService backupService,
  }) {
    return showModalBottomSheet<BackupMode>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => BackupOptionsSheet(backupService: backupService),
    );
  }

  @override
  State<BackupOptionsSheet> createState() => _BackupOptionsSheetState();
}

class _BackupOptionsSheetState extends State<BackupOptionsSheet> {
  late final Future<BackupStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = widget.backupService.inspectBackupStats();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: LiquidGlassSurface(
        borderRadius: 28,
        useBackdropGroup: false,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: FutureBuilder<BackupStats>(
          future: _statsFuture,
          builder: (context, snapshot) {
            final stats = snapshot.data;
            final daysText = stats == null
                ? ''
                : l.backupDaysCount(
                    isPersian
                        ? DiaryDateKey.toPersianDigits('${stats.totalEntries}')
                        : '${stats.totalEntries}',
                  );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: p.inkMuted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(
                  l.backupSheetTitle,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                if (stats == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (stats.totalEntries == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      l.backupNothingToExport,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.inkMuted, fontSize: 13.5),
                    ),
                  )
                else ...[
                  _SimpleBackupTile(
                    icon: Icons.perm_media_outlined,
                    iconColor: p.accentSecondary,
                    title: l.backupModeFullTitle,
                    meta:
                        '$daysText • ${_formatBackupSize(stats.totalFullBytes, isPersian: isPersian)}',
                    onTap: () => Navigator.of(context).pop(BackupMode.full),
                  ),
                  const SizedBox(height: 10),
                  _SimpleBackupTile(
                    icon: Icons.description_outlined,
                    iconColor: p.accent,
                    title: l.backupModeTextOnlyTitle,
                    meta:
                        '$daysText • ${_formatBackupSize(stats.textOnlyBytes, isPersian: isPersian)}',
                    onTap: () => Navigator.of(context).pop(BackupMode.textOnly),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SimpleBackupTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String meta;
  final VoidCallback onTap;

  const _SimpleBackupTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.meta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LiquidGlassSurface(
      isNested: true,
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      stretchOnTouch: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  meta,
                  style: TextStyle(
                    color: p.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.inkMuted, size: 20),
        ],
      ),
    );
  }
}

/// Shown on Restore only when local large backups exist inside the app folder,
/// letting the user restore them directly or browse device storage.
class BackupImportSheet extends StatefulWidget {
  final BackupService backupService;
  final List<LocalBackupFile> initialLocalBackups;

  const BackupImportSheet({
    super.key,
    required this.backupService,
    required this.initialLocalBackups,
  });

  /// Returns `null` if cancelled, `'__PICK_DEVICE__'` to open system picker,
  /// or a direct local file path to restore immediately.
  static Future<String?> show(
    BuildContext context, {
    required BackupService backupService,
    required List<LocalBackupFile> localBackups,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BackupImportSheet(
        backupService: backupService,
        initialLocalBackups: localBackups,
      ),
    );
  }

  static const String pickFromDeviceSentinel = '__PICK_DEVICE__';

  @override
  State<BackupImportSheet> createState() => _BackupImportSheetState();
}

class _BackupImportSheetState extends State<BackupImportSheet> {
  late List<LocalBackupFile> _backups;

  @override
  void initState() {
    super.initState();
    _backups = List.of(widget.initialLocalBackups);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: LiquidGlassSurface(
        borderRadius: 28,
        useBackdropGroup: false,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.inkMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              l.backupRestore,
              style: TextStyle(
                color: p.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _SimpleBackupTile(
              icon: Icons.folder_open_rounded,
              iconColor: p.accent,
              title: l.backupPickFromDevice,
              meta: '.diarybak',
              onTap: () => Navigator.of(context)
                  .pop(BackupImportSheet.pickFromDeviceSentinel),
            ),
            if (_backups.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                l.backupLocalFiles,
                style: TextStyle(
                  color: p.inkMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _backups.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = _backups[idx];
                    final dateStr = DiaryDateKey.formatReadable(
                      DiaryDateKey.fromDateTime(item.modifiedAt),
                      isPersian: isPersian,
                    );
                    final sizeStr =
                        _formatBackupSize(item.sizeBytes, isPersian: isPersian);
                    return LiquidGlassSurface(
                      isNested: true,
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      onTap: () => Navigator.of(context).pop(item.file.path),
                      child: Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            color: p.accentSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dateStr,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  sizeStr,
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              CupertinoIcons.trash,
                              size: 18,
                              color: p.danger,
                            ),
                            onPressed: () async {
                              await widget.backupService
                                  .deleteLocalBackup(item.file);
                              if (mounted) {
                                setState(() => _backups.removeAt(idx));
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
