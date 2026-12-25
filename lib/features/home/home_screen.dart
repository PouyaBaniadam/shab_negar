import 'dart:async';
import 'dart:io' show Platform;
import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide LiquidGlassScope;
import 'package:shamsi_date/shamsi_date.dart';
import 'package:thanos_snap_effect/thanos_snap_effect.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/diary_glass_toast.dart';
import '../../core/widgets/diary_silky_scroll.dart';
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
import 'widgets/platform_downloads_sheet.dart';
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
  static const int _recentLimit = 60;

  static const SnappableParticleSize _desktopCardParticleSize =
      SnappableParticleSize.absoluteDp(width: 2, height: 2);
  static const SnappableParticleSize _mobileCardParticleSize =
      SnappableParticleSize.squareFromRelativeWidth(0.0045);

  final Map<String, ThanosSnapController> _snapControllers = {};
  final TextEditingController _searchCtrl = TextEditingController();
  final List<String> _selectedTags = [];
  Map<String, int> _coOccurrenceCounts = const {};
  DateTime _focusedDate = DateTime.now();
  Map<String, DiaryMood?> _monthIndicators = {};
  List<DiaryEntry> _recentEntries = [];
  List<String> _allTags = [];
  String _searchQuery = '';
  bool? _lastIsPersian;
  bool _isExportingBackup = false;
  bool _isImportingBackup = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.reminderService.attachOpenTodayHandler(() {
        if (mounted) _openDay(DiaryDateKey.todayKey());
      });
    });
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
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

  static String _normalizeSearch(String raw) {
    return raw
        .trim()
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .toLowerCase();
  }

  void _onSearchChanged() {
    final next = _normalizeSearch(_searchCtrl.text);
    if (next == _searchQuery || !mounted) return;
    setState(() => _searchQuery = next);
  }

  bool _isTagSelected(String tag) {
    final lower = tag.toLowerCase();
    return _selectedTags.any((t) => t.toLowerCase() == lower);
  }

  void _toggleTagFilter(String tag) {
    HapticFeedback.selectionClick();
    setState(() {
      final lower = tag.toLowerCase();
      final idx = _selectedTags.indexWhere((t) => t.toLowerCase() == lower);
      if (idx >= 0) {
        _selectedTags.removeAt(idx);
      } else {
        _selectedTags.add(tag);
      }
    });
    _refresh();
  }

  void _clearTagFilters() {
    if (_selectedTags.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedTags.clear());
    _refresh();
  }

  List<DiaryEntry> get _visibleEntries {
    if (_searchQuery.isEmpty) return _recentEntries;
    return _recentEntries.where((entry) {
      if (_normalizeSearch(entry.title).contains(_searchQuery)) return true;
      if (_normalizeSearch(entry.markdownContent).contains(_searchQuery)) {
        return true;
      }
      return entry.tags.any((t) => _normalizeSearch(t).contains(_searchQuery));
    }).toList();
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

    final allTagsLower = allTags.map((t) => t.toLowerCase()).toSet();
    _selectedTags.removeWhere((t) => !allTagsLower.contains(t.toLowerCase()));

    List<DiaryEntry> entries;
    if (_selectedTags.isEmpty) {
      entries = await widget.repository.getAllEntries(limit: _recentLimit);
    } else {
      final candidates = await widget.repository.getAllEntries(
        tagFilter: _selectedTags.first,
      );
      if (_selectedTags.length == 1) {
        entries = candidates;
      } else {
        final requiredLower =
            _selectedTags.map((t) => t.toLowerCase()).toSet();
        entries = candidates.where((entry) {
          final entryLower = entry.tags.map((t) => t.toLowerCase()).toSet();
          return requiredLower.every(entryLower.contains);
        }).toList();
      }
    }

    final coCounts = <String, int>{};
    if (_selectedTags.isNotEmpty) {
      for (final entry in entries) {
        for (final tag in entry.tags) {
          final k = tag.toLowerCase();
          coCounts[k] = (coCounts[k] ?? 0) + 1;
        }
      }
    }

    final activeKeys = entries.map((e) => e.dateKey).toSet();
    _snapControllers.removeWhere((k, _) => !activeKeys.contains(k));

    if (mounted) {
      setState(() {
        _monthIndicators = indicators;
        _allTags = allTags;
        _recentEntries = entries;
        _coOccurrenceCounts = coCounts;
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
      initialSelectedTag: initialTag,
      initialSelectedTags:
          initialTag == null && _selectedTags.isNotEmpty
              ? List.of(_selectedTags)
              : null,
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
        DiaryGlassToast.show(
          context,
          message: context.l10n.backupNothingToExport,
          tone: DiaryToastTone.info,
          icon: Icons.info_outline_rounded,
        );
        return;
      }

      final result = await widget.backupService.exportBackup();
      if (result.saved && mounted) {
        final msg = result.savedDirectlyToFolder && result.savedPath != null
            ? context.l10n.backupSavedToFolder(result.savedPath!)
            : context.l10n.backupSuccess;
        DiaryGlassToast.show(
          context,
          message: msg,
          tone: DiaryToastTone.success,
          icon: Icons.cloud_done_rounded,
        );
      }
    } catch (_) {
      if (mounted) {
        DiaryGlassToast.show(
          context,
          message: context.l10n.backupError,
          tone: DiaryToastTone.error,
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
        DiaryGlassToast.show(
          context,
          message: context.l10n.backupImportSuccess,
          tone: DiaryToastTone.success,
          icon: Icons.check_circle_rounded,
        );
      }
    } on InvalidBackupFileException {
      if (mounted) {
        DiaryGlassToast.show(
          context,
          message: context.l10n.backupInvalidFile,
          tone: DiaryToastTone.warning,
        );
      }
    } catch (_) {
      if (mounted) {
        DiaryGlassToast.show(
          context,
          message: context.l10n.backupError,
          tone: DiaryToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isImportingBackup = false);
    }
  }

  DiaryMood? _resolveKnownMood(String dateKey) {
    if (_monthIndicators.containsKey(dateKey)) {
      return _monthIndicators[dateKey];
    }
    for (final entry in _recentEntries) {
      if (entry.dateKey == dateKey) return entry.mood;
    }
    return null;
  }

  Future<void> _openDay(String dateKey) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiaryDetailScreen(
          dateKey: dateKey,
          initialMood: _resolveKnownMood(dateKey),
          repository: widget.repository,
          vaultService: widget.vaultService,
          reminderService: widget.reminderService,
          onTagSelected: (tag) {
            setState(() {
              _selectedTags
                ..clear()
                ..add(tag);
            });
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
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
      ),
    );

    return confirmed == true;
  }

  Future<void> _confirmAndSnapEntry(
    DiaryEntry entry,
    ThanosSnapController snapCtrl,
  ) async {
    final confirmed = await _askConfirmDelete();
    if (confirmed != true || !mounted) return;
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final latestCtrl = _snapControllers[entry.dateKey] ?? snapCtrl;
    final snapped = await latestCtrl.snap();
    if (!snapped && mounted) {
      await _performDeletion(entry);
    }
  }

  Future<void> _performDeletion(DiaryEntry entry) async {
    await widget.vaultService.deleteEntryAndAllMedia(entry.dateKey);
    await widget.reminderService.syncDailyReminder();
    await _refresh();
  }

  Widget _buildSearchField(DiaryPalette p, dynamic l) {
    return LiquidGlassSurface.card(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 18, color: p.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              style: TextStyle(color: p.ink, fontSize: 13),
              decoration: InputDecoration(
                hintText: l.searchEntriesHint,
                hintStyle: TextStyle(color: p.inkMuted, fontSize: 12.5),
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: _searchCtrl.clear,
              child: Icon(Icons.close_rounded, size: 16, color: p.inkMuted),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveAndBar(DiaryPalette p, dynamic l) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: p.accent.withValues(alpha: p.isLight ? 0.08 : 0.13),
        border: Border.all(color: p.accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 28,
              child: DiarySilkyScroll.horizontal(
                builder: (ctx, controller, physics, _) => ListView.builder(
                  controller: controller,
                  physics: physics,
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedTags.length * 2 - 1,
                  itemBuilder: (_, i) {
                    if (i.isOdd) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Center(
                          child: Text(
                            '&',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              color: p.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      );
                    }
                    final tag = _selectedTags[i ~/ 2];
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => _toggleTagFilter(tag),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.accent.withValues(
                              alpha: p.isLight ? 0.18 : 0.26,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '#$tag',
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: p.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _clearTagFilters,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  l.clearFilter,
                  style: TextStyle(
                    color: p.inkMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    DiaryPalette p,
    dynamic l,
    double screenWidth,
    double hPad,
    double topInset,
  ) {
    final btnSize = screenWidth < 430 ? 34.0 : 38.0;
    final iconSize = screenWidth < 430 ? 17.5 : 19.0;

    return Positioned(
      top: topInset + 10,
      left: hPad,
      right: hPad,
      child: LiquidGlassScope(
        quality: GlassQuality.standard,
        useBackdropGroup: false,
        child: Row(
          children: [
            LiquidGlassSurface(
              borderRadius: 24,
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 15, 8),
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
                        size: btnSize,
                        iconSize: iconSize,
                        icon: p.isLight
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                        iconColor: p.ink,
                        onTap: () {
                          final nextBrightness =
                              p.isLight ? Brightness.dark : Brightness.light;
                          widget.prefsService.setBrightness(nextBrightness);
                          ThemeSwitcher.of(switcherContext).changeTheme(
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
                    size: btnSize,
                    iconSize: iconSize,
                    icon: Icons.translate_rounded,
                    iconColor: p.ink,
                    onTap: widget.onToggleLocale,
                  ),
                  const SizedBox(width: 4),
                  LiquidGlassIconButton(
                    grouped: true,
                    size: btnSize,
                    iconSize: iconSize,
                    tooltip: l.downloadsOtherPlatformsTooltip,
                    icon: Icons.devices_rounded,
                    iconColor: p.accent,
                    onTap: () => PlatformDownloadsSheet.show(context),
                  ),
                  const SizedBox(width: 4),
                  _isImportingBackup
                      ? SizedBox.square(
                          dimension: btnSize,
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accent,
                            ),
                          ),
                        )
                      : LiquidGlassIconButton(
                          grouped: true,
                          size: btnSize,
                          iconSize: iconSize,
                          tooltip: l.backupRestore,
                          icon: Icons.file_download_outlined,
                          iconColor: p.ink,
                          onTap: _handleImportBackup,
                        ),
                  const SizedBox(width: 4),
                  _isExportingBackup
                      ? SizedBox.square(
                          dimension: btnSize,
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accent,
                            ),
                          ),
                        )
                      : LiquidGlassIconButton(
                          grouped: true,
                          size: btnSize,
                          iconSize: iconSize,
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
    );
  }

  Widget _buildDesktopBody(
    BuildContext context,
    DiaryPalette p,
    dynamic l, {
    required double screenWidth,
    required double hPad,
    required double topInset,
    required double bottomInset,
    required List<DiaryEntry> visibleEntries,
  }) {
    final sidebarWidth = screenWidth >= 1440 ? 404.0 : 368.0;
    const columnGap = 24.0;
    final rightPaneEndPad = hPad + 8.0;
    final mainPaneWidth =
        screenWidth - hPad - rightPaneEndPad - sidebarWidth - columnGap;
    final crossAxisCount =
        mainPaneWidth >= 1120 ? 3 : (mainPaneWidth >= 620 ? 2 : 1);

    final todayKey = DiaryDateKey.todayKey();
    final hasTodayEntry = _monthIndicators.containsKey(todayKey) ||
        _recentEntries.any((e) => e.dateKey == todayKey);

    return Padding(
      padding: EdgeInsetsDirectional.only(start: hPad),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: sidebarWidth + 12.0,
            child: ScrollbarTheme(
              data: const ScrollbarThemeData(
                crossAxisMargin: 2,
                radius: Radius.circular(8),
                thickness: WidgetStatePropertyAll(5),
              ),
              child: DiarySilkyScroll.vertical(
                builder: (ctx, controller, physics, _) => SingleChildScrollView(
                  controller: controller,
                  physics: physics,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    0,
                    topInset + 76,
                    12.0,
                    bottomInset + 28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TodayHeroCard(
                        todayKey: todayKey,
                        hasTodayEntry: hasTodayEntry,
                        onTap: () => _openDay(todayKey),
                      ),
                      const SizedBox(height: 16),
                      JalaliCalendarCard(
                        focusedDate: _focusedDate,
                        indicators: _monthIndicators,
                        onMonthChanged: (dt) {
                          setState(() => _focusedDate = dt);
                          _refresh();
                        },
                        onDayTap: _openDay,
                        onOpenDateWheel: _openDateWheelPicker,
                      ),
                      const SizedBox(height: 16),
                      _MonthlyMoodSummaryCard(indicators: _monthIndicators),
                      if (_allTags.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _DesktopTagsCard(
                          allTags: _allTags,
                          selectedTags: _selectedTags,
                          coOccurrenceCounts: _coOccurrenceCounts,
                          onOpenExplorer: (anchor) =>
                              _openTagExplorer(morphAnchor: anchor),
                          onToggleTag: _toggleTagFilter,
                          onClearAll: _clearTagFilters,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: columnGap - 12.0),
          Expanded(
            child: ScrollbarTheme(
              data: const ScrollbarThemeData(
                crossAxisMargin: 6,
                radius: Radius.circular(8),
                thickness: WidgetStatePropertyAll(6),
              ),
              child: DiarySilkyScroll.vertical(
                builder: (ctx, controller, physics, _) => CustomScrollView(
                  controller: controller,
                  physics: physics,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        0,
                        topInset + 76,
                        rightPaneEndPad,
                        _selectedTags.length > 1 ? 10 : 14,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildDesktopMainHeader(
                          context,
                          p,
                          l,
                          visibleEntries.length,
                        ),
                      ),
                    ),
                    if (_selectedTags.length > 1)
                      SliverPadding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          0,
                          0,
                          rightPaneEndPad,
                          14,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _buildActiveAndBar(p, l),
                        ),
                      ),
                    if (visibleEntries.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: rightPaneEndPad,
                            bottom: bottomInset + 32,
                          ),
                          child: LiquidGlassSurface.card(
                            borderRadius: 24,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 48,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  (_searchQuery.isNotEmpty ||
                                          _selectedTags.isNotEmpty)
                                      ? Icons.filter_list_off_rounded
                                      : Icons.menu_book_rounded,
                                  size: 36,
                                  color: p.inkMuted.withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  (_searchQuery.isNotEmpty ||
                                          _selectedTags.isNotEmpty)
                                      ? l.searchNoResults
                                      : l.recentEditsEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 14,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (crossAxisCount == 1)
                      SliverPadding(
                        padding: EdgeInsetsDirectional.only(
                          end: rightPaneEndPad,
                          bottom: bottomInset + 32,
                        ),
                        sliver: SliverList.separated(
                          itemCount: visibleEntries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, idx) {
                            final entry = visibleEntries[idx];
                            final snapCtrl = _snapControllers.putIfAbsent(
                              entry.dateKey,
                              () => ThanosSnapController(),
                            );
                            return ThanosSnapDeletable(
                              key: ValueKey('snap_${entry.dateKey}'),
                              controller: snapCtrl,
                              particleSize: _desktopCardParticleSize,
                              onCompleted: () => _performDeletion(entry),
                              child: _RecentEntryCard(
                                entry: entry,
                                selectedTags: _selectedTags,
                                isDesktopGrid: false,
                                onTap: () => _openDay(entry.dateKey),
                                onDeleteTap: () =>
                                    _confirmAndSnapEntry(entry, snapCtrl),
                                onTagTap: _toggleTagFilter,
                              ),
                            );
                          },
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsetsDirectional.only(
                          end: rightPaneEndPad,
                          bottom: bottomInset + 32,
                        ),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            mainAxisExtent: 172,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (_, idx) {
                              final entry = visibleEntries[idx];
                              final snapCtrl = _snapControllers.putIfAbsent(
                                entry.dateKey,
                                () => ThanosSnapController(),
                              );
                              return ThanosSnapDeletable(
                                key: ValueKey('snap_${entry.dateKey}'),
                                controller: snapCtrl,
                                shrinkAfter: false,
                                particleSize: _desktopCardParticleSize,
                                onCompleted: () => _performDeletion(entry),
                                child: _RecentEntryCard(
                                  entry: entry,
                                  selectedTags: _selectedTags,
                                  isDesktopGrid: true,
                                  onTap: () => _openDay(entry.dateKey),
                                  onDeleteTap: () =>
                                      _confirmAndSnapEntry(entry, snapCtrl),
                                  onTagTap: _toggleTagFilter,
                                ),
                              );
                            },
                            childCount: visibleEntries.length,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopMainHeader(
    BuildContext context,
    DiaryPalette p,
    dynamic l,
    int visibleCount,
  ) {
    final countText = context.isPersian
        ? DiaryDateKey.toPersianDigits('$visibleCount')
        : '$visibleCount';
    final hasSingleTag = _selectedTags.length == 1;
    final headerTitle = _selectedTags.isEmpty
        ? l.recentEditsTitle
        : (hasSingleTag ? l.filterByTag(_selectedTags.first) : l.tagsLabel);

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(
                _selectedTags.isNotEmpty
                    ? Icons.tag_rounded
                    : Icons.history_rounded,
                size: 20,
                color: p.accent,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  headerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  countText,
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasSingleTag) ...[
                const SizedBox(width: 10),
                LiquidGlassSurface.card(
                  borderRadius: 14,
                  tintOverride: p.accent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  onTap: _clearTagFilters,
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
                      Icon(Icons.close_rounded, size: 14, color: p.accent),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 280,
          child: _buildSearchField(p, l),
        ),
      ],
    );
  }

  Widget _buildTagsBar(
    BuildContext context,
    DiaryPalette p,
    dynamic l,
    double hPad,
  ) {
    final isPersian = context.isPersian;
    final tagCountStr = isPersian
        ? DiaryDateKey.toPersianDigits('${_allTags.length}')
        : '${_allTags.length}';

    return SizedBox(
      height: 42,
      child: DiarySilkyScroll.horizontal(
        builder: (ctx, controller, physics, _) => ListView(
          controller: controller,
          physics: physics,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: hPad),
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
                  final active = _isTagSelected(tag);
                  final coCount = _coOccurrenceCounts[tag.toLowerCase()] ?? 0;
                  final isDimmed =
                      _selectedTags.isNotEmpty && !active && coCount == 0;
                  return Opacity(
                    opacity: isDimmed ? 0.42 : 1.0,
                    child: LiquidGlassSurface.card(
                      borderRadius: 16,
                      tintOverride: active ? p.accent : null,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      stretchOnTouch: true,
                      onTap: () => _toggleTagFilter(tag),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active) ...[
                            Icon(
                              Icons.check_rounded,
                              size: 13.5,
                              color: p.accent,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            '#$tag',
                            style: TextStyle(
                              color: active ? p.accent : p.ink,
                              fontSize: 12.5,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          if (_selectedTags.isNotEmpty &&
                              !active &&
                              coCount > 0) ...[
                            const SizedBox(width: 5),
                            Text(
                              isPersian
                                  ? DiaryDateKey.toPersianDigits('$coCount')
                                  : '$coCount',
                              style: TextStyle(
                                color: p.inkMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (active) ...[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.close_rounded,
                              size: 13.5,
                              color: p.accent,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBody(
    BuildContext context,
    DiaryPalette p,
    dynamic l, {
    required double hPad,
    required double topInset,
    required double bottomInset,
    required List<DiaryEntry> visibleEntries,
  }) {
    final isDesktopOs =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    final countStr = context.isPersian
        ? DiaryDateKey.toPersianDigits('${visibleEntries.length}')
        : '${visibleEntries.length}';
    final hasSingleTag = _selectedTags.length == 1;
    final headerTitle = _selectedTags.isEmpty
        ? l.recentEditsTitle
        : (hasSingleTag ? l.filterByTag(_selectedTags.first) : l.tagsLabel);

    return ScrollbarTheme(
      data: const ScrollbarThemeData(
        crossAxisMargin: 4,
        radius: Radius.circular(8),
        thickness: WidgetStatePropertyAll(5),
      ),
      child: DiarySilkyScroll.vertical(
        builder: (ctx, controller, physics, _) => CustomScrollView(
          controller: controller,
          physics: physics,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, topInset + 74, hPad, 0),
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
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
              sliver: SliverToBoxAdapter(
                child: _MonthlyMoodSummaryCard(indicators: _monthIndicators),
              ),
            ),
            if (_allTags.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _buildTagsBar(context, p, l, hPad),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(hPad + 4, 18, hPad + 4, 10),
                child: Row(
                  children: [
                    Icon(
                      _selectedTags.isNotEmpty
                          ? Icons.tag_rounded
                          : Icons.history_rounded,
                      size: 18,
                      color: p.accent,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        headerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (visibleEntries.isNotEmpty)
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
                          countStr,
                          style: TextStyle(
                            color: p.accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (hasSingleTag)
                      LiquidGlassSurface.card(
                        borderRadius: 14,
                        tintOverride: p.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        onTap: _clearTagFilters,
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
            if (_selectedTags.length > 1)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 10),
                sliver: SliverToBoxAdapter(
                  child: _buildActiveAndBar(p, l),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
              sliver: SliverToBoxAdapter(
                child: _buildSearchField(p, l),
              ),
            ),
            if (visibleEntries.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(hPad, 6, hPad, bottomInset + 116),
                  child: LiquidGlassSurface.card(
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          (_searchQuery.isNotEmpty || _selectedTags.isNotEmpty)
                              ? Icons.filter_list_off_rounded
                              : Icons.menu_book_rounded,
                          size: 30,
                          color: p.inkMuted.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          (_searchQuery.isNotEmpty || _selectedTags.isNotEmpty)
                              ? l.searchNoResults
                              : l.recentEditsEmpty,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: p.inkMuted,
                            fontSize: 13.5,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 4, hPad, bottomInset + 116),
                sliver: SliverList.separated(
                  itemCount: visibleEntries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 11),
                  itemBuilder: (_, idx) {
                    final entry = visibleEntries[idx];
                    final snapCtrl = _snapControllers.putIfAbsent(
                      entry.dateKey,
                      () => ThanosSnapController(),
                    );

                    return Dismissible(
                      key: ValueKey('recent_${entry.dateKey}'),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) async {
                        final confirmed = await _askConfirmDelete();
                        if (confirmed == true && mounted) {
                          Future.delayed(const Duration(milliseconds: 120),
                              () async {
                            if (!mounted) return;
                            final ctrl =
                                _snapControllers[entry.dateKey] ?? snapCtrl;
                            final snapped = await ctrl.snap();
                            if (!snapped && mounted) {
                              await _performDeletion(entry);
                            }
                          });
                        }
                        return false;
                      },
                      background: Container(
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsets.symmetric(horizontal: 22),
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
                        key: ValueKey('snap_${entry.dateKey}'),
                        controller: snapCtrl,
                        particleSize: isDesktopOs
                            ? _desktopCardParticleSize
                            : _mobileCardParticleSize,
                        onCompleted: () => _performDeletion(entry),
                        child: _RecentEntryCard(
                          entry: entry,
                          selectedTags: _selectedTags,
                          isDesktopGrid: false,
                          onTap: () => _openDay(entry.dateKey),
                          onDeleteTap: () =>
                              _confirmAndSnapEntry(entry, snapCtrl),
                          onTagTap: _toggleTagFilter,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWideDesktop = screenWidth >= 960;
    final isDesktopOs =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    final hPad = isWideDesktop
        ? 24.0
        : (screenWidth > 760
            ? (screenWidth - 720) / 2
            : (isDesktopOs ? 22.0 : 16.0));
    final visibleEntries = _visibleEntries;

    return ThemeSwitchingArea(
      child: Scaffold(
        body: GlassBackdropGroup.hoisted(
          backdrop: Stack(
            fit: StackFit.expand,
            children: [
              const AmbientGlassBackdrop(),
              if (isWideDesktop)
                _buildDesktopBody(
                  context,
                  p,
                  l,
                  screenWidth: screenWidth,
                  hPad: hPad,
                  topInset: topInset,
                  bottomInset: bottomInset,
                  visibleEntries: visibleEntries,
                )
              else
                _buildMobileBody(
                  context,
                  p,
                  l,
                  hPad: hPad,
                  topInset: topInset,
                  bottomInset: bottomInset,
                  visibleEntries: visibleEntries,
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
                  height: bottomInset + (isWideDesktop ? 36 : 84),
                ),
              ),
            ],
          ),
          overlay: Stack(
            fit: StackFit.expand,
            children: [
              _buildTopBar(context, p, l, screenWidth, hPad, topInset),
              if (!isWideDesktop)
                PositionedDirectional(
                  bottom: bottomInset + 22,
                  end: hPad + 4,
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

class _TodayHeroCard extends StatelessWidget {
  final String todayKey;
  final bool hasTodayEntry;
  final VoidCallback onTap;

  const _TodayHeroCard({
    required this.todayKey,
    required this.hasTodayEntry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final readableDate = DiaryDateKey.formatReadable(
      todayKey,
      isPersian: context.isPersian,
    );

    return LiquidGlassSurface.hero(
      borderRadius: 24,
      tintOverride: p.accent,
      padding: const EdgeInsets.all(16),
      stretchOnTouch: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.accent, p.accentSecondary],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              hasTodayEntry ? Icons.auto_stories_rounded : Icons.edit_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasTodayEntry ? l.todayCardOpen : l.todayCardWrite,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  readableDate,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: p.accent,
          ),
        ],
      ),
    );
  }
}

class _MonthlyMoodSummaryCard extends StatelessWidget {
  final Map<String, DiaryMood?> indicators;

  const _MonthlyMoodSummaryCard({required this.indicators});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;
    final totalDays = indicators.length;
    final counts = <DiaryMood, int>{};
    for (final mood in indicators.values) {
      final m = mood ?? DiaryMood.neutral;
      counts[m] = (counts[m] ?? 0) + 1;
    }
    final sortedMoods = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final countStr =
        isPersian ? DiaryDateKey.toPersianDigits('$totalDays') : '$totalDays';

    return LiquidGlassSurface.card(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 17, color: p.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  l.monthlyMoodTitle,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  l.backupDaysCount(countStr),
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (totalDays == 0) ...[
            const SizedBox(height: 10),
            Text(
              l.monthlyMoodEmpty,
              style: TextStyle(color: p.inkMuted, fontSize: 12.5),
            ),
          ] else ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    for (final item in sortedMoods)
                      Expanded(
                        flex: item.value,
                        child: Container(
                          color: item.key.iconColorFor(p.isLight),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in sortedMoods.take(4))
                  Builder(
                    builder: (_) {
                      final color = item.key.iconColorFor(p.isLight);
                      final n = isPersian
                          ? DiaryDateKey.toPersianDigits('${item.value}')
                          : '${item.value}';
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          color: color.withValues(
                            alpha: p.isLight ? 0.14 : 0.22,
                          ),
                          border: Border.all(
                            color: color.withValues(alpha: 0.35),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(item.key.icon, size: 14, color: color),
                            const SizedBox(width: 5),
                            Text(
                              '${item.key.localizedLabel(context)} ($n)',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DesktopTagsCard extends StatelessWidget {
  final List<String> allTags;
  final List<String> selectedTags;
  final Map<String, int> coOccurrenceCounts;
  final ValueChanged<dynamic> onOpenExplorer;
  final ValueChanged<String> onToggleTag;
  final VoidCallback onClearAll;

  const _DesktopTagsCard({
    required this.allTags,
    required this.selectedTags,
    required this.coOccurrenceCounts,
    required this.onOpenExplorer,
    required this.onToggleTag,
    required this.onClearAll,
  });

  bool _isSelected(String tag) {
    final lower = tag.toLowerCase();
    return selectedTags.any((t) => t.toLowerCase() == lower);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;
    final tagCountStr = isPersian
        ? DiaryDateKey.toPersianDigits('${allTags.length}')
        : '${allTags.length}';

    return LiquidGlassSurface.card(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tag_rounded, size: 17, color: p.accent),
              const SizedBox(width: 6),
              Text(
                l.tagsLabel,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.16),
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
              const Spacer(),
              if (selectedTags.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: onClearAll,
                  child: Text(
                    l.clearFilter,
                    style: TextStyle(
                      color: p.inkMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              GlassMorphTrigger(
                builder: (_, anchor) => TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => onOpenExplorer(anchor),
                  child: Text(
                    l.tagsExploreAll,
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final tag in allTags)
                Builder(
                  builder: (_) {
                    final active = _isSelected(tag);
                    final coCount = coOccurrenceCounts[tag.toLowerCase()] ?? 0;
                    final isDimmed =
                        selectedTags.isNotEmpty && !active && coCount == 0;
                    return Opacity(
                      opacity: isDimmed ? 0.42 : 1.0,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: LiquidSpringInteraction(
                          onTap: () => onToggleTag(tag),
                          borderRadius: BorderRadius.circular(11),
                          maxDragOffset: 2.0,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              color: active
                                  ? p.accent.withValues(
                                      alpha: p.isLight ? 0.22 : 0.30,
                                    )
                                  : (p.isLight
                                      ? Colors.white.withValues(alpha: 0.50)
                                      : Colors.white.withValues(alpha: 0.08)),
                              border: Border.all(
                                color: active
                                    ? p.accent
                                    : (p.isLight
                                        ? Colors.white.withValues(alpha: 0.72)
                                        : Colors.white.withValues(alpha: 0.14)),
                                width: active ? 1.3 : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (active) ...[
                                  Icon(
                                    Icons.check_rounded,
                                    size: 13,
                                    color: p.accent,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  '#$tag',
                                  style: TextStyle(
                                    color: active ? p.accent : p.ink,
                                    fontSize: 12,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                if (selectedTags.isNotEmpty &&
                                    !active &&
                                    coCount > 0) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 0.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.inkMuted.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isPersian
                                          ? DiaryDateKey.toPersianDigits(
                                              '$coCount',
                                            )
                                          : '$coCount',
                                      style: TextStyle(
                                        color: p.inkMuted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentEntryCard extends StatelessWidget {
  final DiaryEntry entry;
  final List<String> selectedTags;
  final bool isDesktopGrid;
  final VoidCallback onTap;
  final VoidCallback? onDeleteTap;
  final ValueChanged<String> onTagTap;

  const _RecentEntryCard({
    required this.entry,
    required this.selectedTags,
    required this.isDesktopGrid,
    required this.onTap,
    this.onDeleteTap,
    required this.onTagTap,
  });

  bool _isSelected(String tag) {
    final lower = tag.toLowerCase();
    return selectedTags.any((t) => t.toLowerCase() == lower);
  }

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
    final l = context.l10n;
    final accent = entry.mood?.iconColorFor(p.isLight) ?? p.accent;
    final snippet = _buildSnippet(entry.markdownContent);

    final hasImage = entry.markdownContent.contains('::media[image|');
    final hasVideo = entry.markdownContent.contains('::media[video|');
    final hasAudio = entry.markdownContent.contains('::media[audio|');

    final tagsWidget = entry.tags.isEmpty
        ? null
        : isDesktopGrid
            ? SizedBox(
                height: 25,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < entry.tags.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        _buildTagChip(p, entry.tags[i]),
                      ],
                    ],
                  ),
                ),
              )
            : Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final tag in entry.tags) _buildTagChip(p, tag),
                ],
              );

    return Stack(
      fit: isDesktopGrid ? StackFit.expand : StackFit.loose,
      children: [
        LiquidGlassSurface.card(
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
                        if (onDeleteTap != null) const SizedBox(width: 30),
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
                    if (isDesktopGrid) const Spacer(),
                    if (tagsWidget != null) ...[
                      SizedBox(height: isDesktopGrid ? 6 : 8),
                      tagsWidget,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (onDeleteTap != null)
          PositionedDirectional(
            top: 6,
            end: 6,
            child: Tooltip(
              message: l.deleteDayTooltip,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onDeleteTap,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      CupertinoIcons.trash,
                      size: 16,
                      color: p.danger.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTagChip(DiaryPalette p, String tag) {
    final isSelected = _isSelected(tag);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: LiquidSpringInteraction(
        onTap: () => onTagTap(tag),
        borderRadius: BorderRadius.circular(8),
        maxDragOffset: 2.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: p.accent.withValues(alpha: isSelected ? 0.26 : 0.14),
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? Border.all(color: p.accent, width: 1.0) : null,
          ),
          child: Text(
            '#$tag',
            style: TextStyle(
              color: p.accent,
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}