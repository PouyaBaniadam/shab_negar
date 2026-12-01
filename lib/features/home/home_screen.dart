import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/ios_wheel_date_picker_sheet.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../data/services/app_preferences_service.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/daily_reminder_service.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/diary_entry.dart';
import '../../domain/models/mood.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/l10n_extension.dart';
import '../diary/diary_detail_screen.dart';
import '../markdown/diary_media_syntax.dart';
import 'widgets/backup_options_sheet.dart';
import 'widgets/jalali_calendar_card.dart';

class HomeScreen extends StatefulWidget {
  final AppPreferencesService prefsService;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final BackupService backupService;
  final DailyReminderService reminderService;
  final VoidCallback onToggleLocale;

  const HomeScreen({
    super.key,
    required this.prefsService,
    required this.repository,
    required this.vaultService,
    required this.backupService,
    required this.reminderService,
    required this.onToggleLocale,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _recentLimit = 20;

  DateTime _focusedDate = DateTime.now();
  Map<String, DiaryMood?> _monthIndicators = {};
  List<DiaryEntry> _recentEntries = [];
  String? _activeTagFilter;
  bool? _lastIsPersian;
  bool _isExportingBackup = false;
  bool _isImportingBackup = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.reminderService.attachOpenTodayHandler(() {
        if (mounted) _openDay(DiaryDateKey.todayKey());
      });
    });
  }

  @override
  void dispose() {
    widget.reminderService.detachOpenTodayHandler();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isPersian = context.isPersian;
    if (_lastIsPersian != isPersian) {
      _lastIsPersian = isPersian;
      _refresh(isPersianOverride: isPersian);
    }
  }

  Future<void> _refresh({bool? isPersianOverride}) async {
    final isPersian = isPersianOverride ?? (_lastIsPersian ?? true);

    final String start;
    final String end;
    if (isPersian) {
      final j = Jalali.fromDateTime(_focusedDate);
      start = DiaryDateKey.fromJalali(Jalali(j.year, j.month, 1));
      end = DiaryDateKey.fromJalali(Jalali(j.year, j.month, j.monthLength));
    } else {
      final lastDay =
          DateTime(_focusedDate.year, _focusedDate.month + 1, 0).day;
      start = DiaryDateKey.fromDateTime(
        DateTime(_focusedDate.year, _focusedDate.month, 1),
      );
      end = DiaryDateKey.fromDateTime(
        DateTime(_focusedDate.year, _focusedDate.month, lastDay),
      );
    }

    final indicators =
        await widget.repository.getMonthEntryIndicators(start, end);
    final entries = await widget.repository.getAllEntries(
      tagFilter: _activeTagFilter,
      limit: _recentLimit,
    );

    if (mounted) {
      setState(() {
        _monthIndicators = indicators;
        _recentEntries = entries;
      });
    }
  }

  Future<void> _openDateWheelPicker() async {
    final chosenKey = await IosWheelDatePickerSheet.show(
      context,
      initialDate: _focusedDate,
      repository: widget.repository,
    );
    if (chosenKey == null || !mounted) return;
    setState(() => _focusedDate = DiaryDateKey.toDateTime(chosenKey));
    await _openDay(chosenKey);
  }

  Future<void> _handleExportBackup() async {
    if (_isExportingBackup || _isImportingBackup) return;

    final selectedMode = await BackupOptionsSheet.show(
      context,
      backupService: widget.backupService,
    );
    if (selectedMode == null || !mounted) return;

    setState(() => _isExportingBackup = true);
    try {
      final result = await widget.backupService.exportBackup(
        mode: selectedMode,
      );
      if (result.saved && mounted) {
        final msg = result.savedDirectlyToFolder && result.savedPath != null
            ? context.l10n.backupSavedToFolder(result.savedPath!)
            : context.l10n.backupSuccess;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.backupError)),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingBackup = false);
    }
  }

  Future<void> _handleImportBackup() async {
    if (_isExportingBackup || _isImportingBackup) return;
    setState(() => _isImportingBackup = true);
    try {
      int? count;
      final localBackups = await widget.backupService.listLocalBackups();
      if (!mounted) return;

      if (localBackups.isNotEmpty) {
        final choice = await BackupImportSheet.show(
          context,
          backupService: widget.backupService,
          localBackups: localBackups,
        );
        if (choice == null) return;
        if (choice == BackupImportSheet.pickFromDeviceSentinel) {
          count = await widget.backupService.importBackupWithOverride();
        } else {
          count = await widget.backupService.importBackupFromFile(choice);
        }
      } else {
        count = await widget.backupService.importBackupWithOverride();
      }

      if (count != null && mounted) {
        await _refresh();
        await widget.reminderService.syncDailyReminder();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.backupImportSuccess)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.backupError)),
        );
      }
    } finally {
      if (mounted) setState(() => _isImportingBackup = false);
    }
  }

  Future<void> _openDay(String dateKey) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiaryDetailScreen(
          dateKey: dateKey,
          repository: widget.repository,
          vaultService: widget.vaultService,
          reminderService: widget.reminderService,
          onTagSelected: (tag) {
            setState(() => _activeTagFilter = tag);
            _refresh();
          },
        ),
      ),
    );
    await _refresh();
  }

  Future<bool> _confirmAndDeleteEntry(DiaryEntry entry) async {
    final p = context.palette;
    final l = context.l10n;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: LiquidGlassSurface(
          borderRadius: 24,
          useBackdropGroup: false,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.delete_forever_rounded, color: p.danger, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.deleteDayTitle,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l.deleteDayMessage,
                style: TextStyle(
                  color: p.inkMuted,
                  fontSize: 13.5,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(l.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: p.danger),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(l.deleteDayAction),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true) return false;
    await widget.vaultService.deleteEntryAndAllMedia(entry.dateKey);
    await widget.reminderService.syncDailyReminder();
    await _refresh();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return ThemeSwitchingArea(
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AmbientGlassBackdrop(),
            SafeArea(
              child: Column(
                children: [
                  // Fixed top glass header bar.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: LiquidGlassScope(
                      child: Row(
                        children: [
                          LiquidGlassSurface(
                            borderRadius: 22,
                            padding: const EdgeInsetsDirectional.fromSTEB(
                                10, 7, 15, 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/shab_negar_emblem.png',
                                  width: 26,
                                  height: 26,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l.appTitle,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          LiquidGlassPillGroup(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ThemeSwitcher(
                                  builder: (switcherContext) {
                                    return LiquidGlassIconButton(
                                      grouped: true,
                                      size: 38,
                                      iconSize: 19,
                                      icon: p.isLight
                                          ? Icons.dark_mode_outlined
                                          : Icons.light_mode_outlined,
                                      iconColor: p.ink,
                                      onTap: () {
                                        final nextBrightness = p.isLight
                                            ? Brightness.dark
                                            : Brightness.light;
                                        widget.prefsService
                                            .setBrightness(nextBrightness);
                                        ThemeSwitcher.of(switcherContext)
                                            .changeTheme(
                                          theme: AppTheme.build(nextBrightness),
                                          isReversed: !p.isLight,
                                        );
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(width: 4),
                                LiquidGlassIconButton(
                                  grouped: true,
                                  size: 38,
                                  iconSize: 19,
                                  icon: Icons.translate_rounded,
                                  iconColor: p.ink,
                                  onTap: widget.onToggleLocale,
                                ),
                                const SizedBox(width: 4),
                                _isImportingBackup
                                    ? SizedBox.square(
                                        dimension: 38,
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: p.accent,
                                          ),
                                        ),
                                      )
                                    : LiquidGlassIconButton(
                                        grouped: true,
                                        size: 38,
                                        iconSize: 19,
                                        tooltip: l.backupRestore,
                                        icon: Icons.file_download_outlined,
                                        iconColor: p.ink,
                                        onTap: _handleImportBackup,
                                      ),
                                const SizedBox(width: 4),
                                _isExportingBackup
                                    ? SizedBox.square(
                                        dimension: 38,
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: p.accent,
                                          ),
                                        ),
                                      )
                                    : LiquidGlassIconButton(
                                        grouped: true,
                                        size: 38,
                                        iconSize: 19,
                                        tooltip: l.backupExport,
                                        icon: Icons.file_upload_outlined,
                                        iconColor: p.ink,
                                        onTap: _handleExportBackup,
                                      ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Calendar + Recent Edits (top 20 sorted by last updated).
                  Expanded(
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                            child: JalaliCalendarCard(
                              focusedDate: _focusedDate,
                              indicators: _monthIndicators,
                              onMonthChanged: (dt) {
                                setState(() => _focusedDate = dt);
                                _refresh();
                              },
                              onDayTap: _openDay,
                              onOpenDateWheel: _openDateWheelPicker,
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.history_rounded,
                                  size: 18,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  l.recentEditsTitle,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (_recentEntries.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      context.isPersian
                                          ? DiaryDateKey.toPersianDigits(
                                              '${_recentEntries.length}',
                                            )
                                          : '${_recentEntries.length}',
                                      style: TextStyle(
                                        color: p.accent,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                const Spacer(),
                                if (_activeTagFilter != null)
                                  LiquidGlassSurface(
                                    borderRadius: 14,
                                    tintOverride: p.accent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    onTap: () {
                                      setState(() => _activeTagFilter = null);
                                      _refresh();
                                    },
                                    stretchOnTouch: true,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '#$_activeTagFilter',
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: p.ink,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (_recentEntries.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 6, 16, 108),
                              child: LiquidGlassSurface(
                                borderRadius: 22,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 28,
                                ),
                                child: Text(
                                  l.recentEditsEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 13.5,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
                            sliver: SliverList.separated(
                              itemCount: _recentEntries.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 11),
                              itemBuilder: (_, idx) {
                                final entry = _recentEntries[idx];
                                return Dismissible(
                                  key: ValueKey('recent_${entry.dateKey}'),
                                  direction: DismissDirection.endToStart,
                                  confirmDismiss: (_) =>
                                      _confirmAndDeleteEntry(entry),
                                  background: Container(
                                    alignment: AlignmentDirectional.centerEnd,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 22,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.danger.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: p.danger.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.delete_outline_rounded,
                                      color: p.danger,
                                      size: 24,
                                    ),
                                  ),
                                  child: _RecentEntryCard(
                                    entry: entry,
                                    onTap: () => _openDay(entry.dateKey),
                                    onDeleteTap: () =>
                                        _confirmAndDeleteEntry(entry),
                                    onTagTap: (tag) {
                                      setState(() => _activeTagFilter = tag);
                                      _refresh();
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Floating Liquid Glass action orb for today's entry.
            PositionedDirectional(
              bottom: 24,
              end: 20,
              child: SafeArea(
                top: false,
                child: LiquidGlassSurface(
                  isCircular: true,
                  variant: GlassVariant.clear,
                  tintOverride: p.accent,
                  stretchOnTouch: true,
                  onTap: () => _openDay(DiaryDateKey.todayKey()),
                  child: SizedBox.square(
                    dimension: 60,
                    child: Icon(Icons.edit_rounded, color: p.ink, size: 26),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentEntryCard extends StatelessWidget {
  final DiaryEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDeleteTap;
  final ValueChanged<String> onTagTap;

  const _RecentEntryCard({
    required this.entry,
    required this.onTap,
    required this.onDeleteTap,
    required this.onTagTap,
  });

  static String _buildSnippet(String markdown) {
    return markdown
        .replaceAll(DiaryMediaToken.inlineExtractPattern, ' ')
        .replaceAll(RegExp(r'::align\[(?:left|center|right)\]::\s*'), '')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(
          RegExp(
            r'^>\s*\[!(?:NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*',
            multiLine: true,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'(^|\n)\s*(?:#{1,6}\s+|>\s*|-\s*\[[ xX]\]\s*|[-*]\s+|\d+\.\s+|---+\s*)',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'(\*\*|~~|`|_)'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final accent = entry.mood?.iconColorFor(p.isLight) ?? p.accent;
    final snippet = _buildSnippet(entry.markdownContent);

    final hasImage = entry.markdownContent.contains('::media[image|');
    final hasVideo = entry.markdownContent.contains('::media[video|');
    final hasAudio = entry.markdownContent.contains('::media[audio|');

    return LiquidGlassSurface(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      tintOverride: entry.mood?.color,
      stretchOnTouch: true,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 3.5,
              margin: const EdgeInsetsDirectional.only(
                end: 12,
                top: 2,
                bottom: 2,
              ),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (entry.mood != null) ...[
                        Icon(entry.mood!.icon, size: 16, color: accent),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          DiaryDateKey.formatReadable(
                            entry.dateKey,
                            isPersian: context.isPersian,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasImage)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 6),
                          child: Icon(
                            Icons.image_outlined,
                            size: 14,
                            color: p.inkMuted,
                          ),
                        ),
                      if (hasVideo)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 5),
                          child: Icon(
                            Icons.videocam_outlined,
                            size: 15,
                            color: p.inkMuted,
                          ),
                        ),
                      if (hasAudio)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 5),
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            size: 14,
                            color: p.inkMuted,
                          ),
                        ),
                      const SizedBox(width: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: onDeleteTap,
                        child: Tooltip(
                          message: l.deleteDayTooltip,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                              color: p.danger.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (entry.title.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (snippet.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.inkMuted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (entry.tags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final tag in entry.tags)
                          GestureDetector(
                            onTap: () => onTagTap(tag),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '#$tag',
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
