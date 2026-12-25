import 'dart:async';
import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide LiquidGlassScope;
import 'package:shamsi_date/shamsi_date.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/ios_wheel_date_picker_sheet.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_scroll_edge_fade.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
import '../../core/widgets/thanos_snap_deletable.dart';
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
import 'widgets/tag_explorer_sheet.dart';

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

  final Map<String, ThanosSnapController> _snapControllers = {};
  DateTime _focusedDate = DateTime.now();
  Map<String, DiaryMood?> _monthIndicators = {};
  List<DiaryEntry> _recentEntries = [];
  List<String> _allTags = [];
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
    _snapControllers.clear();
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
    final allTags = await widget.repository.getAllTags();

    if (_activeTagFilter != null && !allTags.contains(_activeTagFilter)) {
      _activeTagFilter = null;
    }

    final entries = await widget.repository.getAllEntries(
      tagFilter: _activeTagFilter,
      limit: _activeTagFilter == null ? _recentLimit : null,
    );

    final activeKeys = entries.map((e) => e.dateKey).toSet();
    _snapControllers.removeWhere((k, _) => !activeKeys.contains(k));

    if (mounted) {
      setState(() {
        _monthIndicators = indicators;
        _allTags = allTags;
        _recentEntries = entries;
      });
    }
  }

  Future<void> _openTagExplorer({
    String? initialTag,
    dynamic morphAnchor,
  }) async {
    if (_allTags.isEmpty) return;
    final chosenDateKey = await TagExplorerSheet.show(
      context,
      repository: widget.repository,
      allTags: _allTags,
      initialSelectedTag: initialTag ?? _activeTagFilter,
      morphFrom: morphAnchor,
    );
    if (chosenDateKey == null || !mounted) return;
    await _openDay(chosenDateKey);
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

    setState(() => _isExportingBackup = true);
    try {
      final stats = await widget.backupService.inspectBackupStats();
      if (!mounted) return;

      if (stats.totalEntries == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.backupNothingToExport)),
        );
        return;
      }

      final result = await widget.backupService.exportBackup();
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
    } on InvalidBackupFileException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.backupInvalidFile)),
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

  Future<bool> _askConfirmDelete() async {
    final p = context.palette;
    final l = context.l10n;

    final confirmed = await showLiquidGlassDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: LiquidGlassSurface(
          borderRadius: 26,
          useBackdropGroup: false,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.trash, color: p.danger, size: 22),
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

    return confirmed == true;
  }

  Future<void> _performDeletion(DiaryEntry entry) async {
    await widget.vaultService.deleteEntryAndAllMedia(entry.dateKey);
    await widget.reminderService.syncDailyReminder();
    await _refresh();
  }

  Widget _buildTagsBar(BuildContext context, DiaryPalette p, dynamic l) {
    final tagCountStr = context.isPersian
        ? DiaryDateKey.toPersianDigits('${_allTags.length}')
        : '${_allTags.length}';

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          GlassMorphTrigger(
            builder: (_, anchor) => LiquidGlassSurface.card(
              borderRadius: 16,
              tintOverride: p.accent,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              stretchOnTouch: true,
              onTap: () => _openTagExplorer(morphAnchor: anchor),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tag_rounded, size: 16, color: p.accent),
                  const SizedBox(width: 5),
                  Text(
                    l.tagsLabel,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tagCountStr,
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (int i = 0; i < _allTags.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Builder(
              builder: (_) {
                final tag = _allTags[i];
                final active = _activeTagFilter == tag;
                return LiquidGlassSurface.card(
                  borderRadius: 16,
                  tintOverride: active ? p.accent : null,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  stretchOnTouch: true,
                  onTap: () {
                    setState(() {
                      _activeTagFilter = active ? null : tag;
                    });
                    _refresh();
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '#$tag',
                        style: TextStyle(
                          color: active ? p.accent : p.ink,
                          fontSize: 12.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      if (active) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.close_rounded, size: 13.5, color: p.accent),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ThemeSwitchingArea(
      child: Scaffold(
        body: GlassBackdropGroup.hoisted(
          backdrop: Stack(
            fit: StackFit.expand,
            children: [
              const AmbientGlassBackdrop(),
              CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, topInset + 74, 16, 0),
                    sliver: SliverToBoxAdapter(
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
                  if (_allTags.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: _buildTagsBar(context, p, l),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                      child: Row(
                        children: [
                          Icon(
                            _activeTagFilter != null
                                ? Icons.tag_rounded
                                : Icons.history_rounded,
                            size: 18,
                            color: p.accent,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            _activeTagFilter != null
                                ? l.filterByTag(_activeTagFilter!)
                                : l.recentEditsTitle,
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
                            LiquidGlassSurface.card(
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
                                    l.clearFilter,
                                    style: TextStyle(
                                      color: p.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.close_rounded,
                                    size: 14,
                                    color: p.accent,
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
                        padding: EdgeInsets.fromLTRB(
                          16,
                          6,
                          16,
                          bottomInset + 116,
                        ),
                        child: LiquidGlassSurface.card(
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
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        bottomInset + 116,
                      ),
                      sliver: SliverList.separated(
                        itemCount: _recentEntries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 11),
                        itemBuilder: (_, idx) {
                          final entry = _recentEntries[idx];
                          final snapCtrl = _snapControllers.putIfAbsent(
                            entry.dateKey,
                            () => ThanosSnapController(),
                          );

                          return Dismissible(
                            key: ValueKey('recent_${entry.dateKey}'),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) async {
                              final confirmed = await _askConfirmDelete();
                              if (confirmed == true) {
                                Future.delayed(
                                  const Duration(milliseconds: 150),
                                  () => snapCtrl.snap(),
                                );
                              }
                              return false;
                            },
                            background: Container(
                              alignment: AlignmentDirectional.centerEnd,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 22),
                              decoration: BoxDecoration(
                                color: p.danger.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: p.danger.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Icon(
                                CupertinoIcons.trash,
                                color: p.danger,
                                size: 24,
                              ),
                            ),
                            child: ThanosSnapDeletable(
                              controller: snapCtrl,
                              onCompleted: () => _performDeletion(entry),
                              child: _RecentEntryCard(
                                entry: entry,
                                activeTagFilter: _activeTagFilter,
                                onTap: () => _openDay(entry.dateKey),
                                onTagTap: (tag) {
                                  setState(() {
                                    _activeTagFilter =
                                        _activeTagFilter == tag ? null : tag;
                                  });
                                  _refresh();
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LiquidScrollEdgeFade(
                  isTop: true,
                  height: topInset + 72,
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: LiquidScrollEdgeFade(
                  isTop: false,
                  height: bottomInset + 84,
                ),
              ),
            ],
          ),
          overlay: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: topInset + 10,
                left: 16,
                right: 16,
                child: LiquidGlassScope(
                  quality: GlassQuality.standard,
                  useBackdropGroup: false,
                  child: Row(
                    children: [
                      LiquidGlassSurface(
                        borderRadius: 24,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          10,
                          8,
                          15,
                          8,
                        ),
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
                                fontSize: 17.5,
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
              PositionedDirectional(
                bottom: bottomInset + 22,
                end: 20,
                child: LiquidGlassScope(
                  variant: GlassVariant.clear,
                  quality: GlassQuality.standard,
                  useBackdropGroup: false,
                  child: LiquidGlassSurface(
                    isCircular: true,
                    variant: GlassVariant.clear,
                    quality: GlassQuality.standard,
                    tintOverride: p.accent,
                    stretchOnTouch: true,
                    inflateOnTouch: true,
                    onTap: () => _openDay(DiaryDateKey.todayKey()),
                    child: SizedBox.square(
                      dimension: 62,
                      child: Icon(Icons.edit_rounded, color: p.ink, size: 26),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentEntryCard extends StatelessWidget {
  final DiaryEntry entry;
  final String? activeTagFilter;
  final VoidCallback onTap;
  final ValueChanged<String> onTagTap;

  const _RecentEntryCard({
    required this.entry,
    required this.activeTagFilter,
    required this.onTap,
    required this.onTagTap,
  });

  static String _buildSnippet(String markdown) {
    final sample =
        markdown.length > 600 ? markdown.substring(0, 600) : markdown;
    return sample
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
    final accent = entry.mood?.iconColorFor(p.isLight) ?? p.accent;
    final snippet = _buildSnippet(entry.markdownContent);

    final hasImage = entry.markdownContent.contains('::media[image|');
    final hasVideo = entry.markdownContent.contains('::media[video|');
    final hasAudio = entry.markdownContent.contains('::media[audio|');

    return LiquidGlassSurface.card(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      tintOverride: entry.mood?.color,
      stretchOnTouch: true,
      onTap: onTap,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: 2,
            bottom: 2,
            child: Container(
              width: 3.5,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 15.5),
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
                        Builder(
                          builder: (_) {
                            final isSelected = activeTagFilter == tag;
                            return LiquidSpringInteraction(
                              onTap: () => onTagTap(tag),
                              borderRadius: BorderRadius.circular(8),
                              maxDragOffset: 2.0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: p.accent.withValues(
                                    alpha: isSelected ? 0.26 : 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: isSelected
                                      ? Border.all(
                                          color: p.accent,
                                          width: 1.0,
                                        )
                                      : null,
                                ),
                                child: Text(
                                  '#$tag',
                                  style: TextStyle(
                                    color: p.accent,
                                    fontSize: 11.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
