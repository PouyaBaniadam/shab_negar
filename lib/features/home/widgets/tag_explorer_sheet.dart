import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../core/theme/diary_palette.dart';
import '../../../core/utils/jalali_calendar_helper.dart';
import '../../../core/widgets/diary_silky_scroll.dart';
import '../../../core/widgets/liquid_glass_surface.dart';
import '../../../core/widgets/liquid_spring_interaction.dart';
import '../../../domain/models/diary_entry.dart';
import '../../../domain/repositories/i_diary_repository.dart';
import '../../../l10n/l10n_extension.dart';

/// Multi-tag explorer with real AND intersection filtering, live co-occurrence
/// counts on compatible tags, active `#tag1 & #tag2` filter bar, and clean
/// scrollbar gutter padding aligned with the sheet chrome.
class TagExplorerSheet extends StatefulWidget {
  final IDiaryRepository repository;
  final List<String> allTags;
  final String? initialSelectedTag;
  final List<String>? initialSelectedTags;

  const TagExplorerSheet({
    super.key,
    required this.repository,
    required this.allTags,
    this.initialSelectedTag,
    this.initialSelectedTags,
  });

  static Future<String?> show(
    BuildContext context, {
    required IDiaryRepository repository,
    required List<String> allTags,
    String? initialSelectedTag,
    List<String>? initialSelectedTags,
    dynamic morphFrom,
  }) {
    return showLiquidGlassModalSheet<String>(
      context: context,
      morphFrom: morphFrom,
      detents: const {GlassSheetDetent.fitted},
      builder: (_) => TagExplorerSheet(
        repository: repository,
        allTags: allTags,
        initialSelectedTag: initialSelectedTag,
        initialSelectedTags: initialSelectedTags,
      ),
    );
  }

  @override
  State<TagExplorerSheet> createState() => _TagExplorerSheetState();
}

class _TagExplorerSheetState extends State<TagExplorerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final List<String> _selectedTags = [];
  Map<String, int> _coOccurrenceCounts = const {};
  String _searchQuery = '';
  List<DiaryEntry> _matchingEntries = [];
  bool _loading = true;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    final initialList = widget.initialSelectedTags;
    if (initialList != null && initialList.isNotEmpty) {
      for (final tag in initialList) {
        if (tag.trim().isNotEmpty && !_isTagSelected(tag)) {
          _selectedTags.add(tag);
        }
      }
    } else {
      final initial = widget.initialSelectedTag;
      if (initial != null && initial.trim().isNotEmpty) {
        _selectedTags.add(initial);
      }
    }
    _searchCtrl.addListener(_onSearchChanged);
    _loadEntriesForSelectedTags();
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final q = _searchCtrl.text
        .trim()
        .replaceAll('#', '')
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .toLowerCase();
    if (q == _searchQuery) return;
    setState(() => _searchQuery = q);
  }

  List<String> get _filteredTags {
    if (_searchQuery.isEmpty) return widget.allTags;
    return widget.allTags
        .where((t) => t.toLowerCase().contains(_searchQuery))
        .toList();
  }

  bool _isTagSelected(String tag) {
    final lower = tag.toLowerCase();
    return _selectedTags.any((t) => t.toLowerCase() == lower);
  }

  void _toggleTag(String tag) {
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
    _loadEntriesForSelectedTags();
  }

  void _clearSelectedTags() {
    HapticFeedback.selectionClick();
    setState(() => _selectedTags.clear());
    _loadEntriesForSelectedTags();
  }

  Future<void> _loadEntriesForSelectedTags() async {
    final token = ++_requestToken;
    setState(() => _loading = true);

    final List<DiaryEntry> results;
    if (_selectedTags.isEmpty) {
      results = await widget.repository.getAllEntries();
    } else {
      final candidates = await widget.repository.getAllEntries(
        tagFilter: _selectedTags.first,
      );
      if (_selectedTags.length == 1) {
        results = candidates;
      } else {
        final requiredLower =
            _selectedTags.map((t) => t.toLowerCase()).toSet();
        results = candidates.where((entry) {
          final entryLower = entry.tags.map((t) => t.toLowerCase()).toSet();
          return requiredLower.every(entryLower.contains);
        }).toList();
      }
    }

    if (!mounted || token != _requestToken) return;

    final counts = <String, int>{};
    for (final entry in results) {
      for (final tag in entry.tags) {
        final k = tag.toLowerCase();
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }

    setState(() {
      _matchingEntries = results;
      _coOccurrenceCounts = counts;
      _loading = false;
    });
  }

  String _formatNumber(int value, bool isPersian) {
    return isPersian ? DiaryDateKey.toPersianDigits('$value') : '$value';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.36;
    final visibleTags = _filteredTags;
    final countStr = _formatNumber(_matchingEntries.length, isPersian);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.tag_rounded, color: p.accent, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.tagsLabel,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!_loading)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l.backupDaysCount(countStr),
                          style: TextStyle(
                            color: p.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(width: 6),
                    LiquidGlassIconButton(
                      grouped: true,
                      size: 34,
                      iconSize: 18,
                      icon: Icons.close_rounded,
                      iconColor: p.inkMuted,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Active AND expression bar (`#tag1 & #tag2`) + Clear button
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _selectedTags.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: p.accent.withValues(
                              alpha: p.isLight ? 0.08 : 0.13,
                            ),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 28,
                                  child: DiarySilkyScroll.horizontal(
                                    builder: (ctx, controller, physics, _) =>
                                        ListView.builder(
                                      controller: controller,
                                      physics: physics,
                                      scrollDirection: Axis.horizontal,
                                      itemCount: _selectedTags.length * 2 - 1,
                                      itemBuilder: (_, i) {
                                        if (i.isOdd) {
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            child: Center(
                                              child: Text(
                                                '&',
                                                textDirection:
                                                    TextDirection.ltr,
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
                                            onTap: () => _toggleTag(tag),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: p.accent.withValues(
                                                  alpha:
                                                      p.isLight ? 0.18 : 0.26,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: p.accent.withValues(
                                                    alpha: 0.55,
                                                  ),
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
                                                      fontWeight:
                                                          FontWeight.w700,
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
                                  onTap: _clearSelectedTags,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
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
                        ),
                      ),
              ),

              // Live tag search box
              if (widget.allTags.length > 5) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: p.isLight
                          ? Colors.black.withValues(alpha: 0.04)
                          : Colors.white.withValues(alpha: 0.07),
                      border: Border.all(
                        color: p.isLight
                            ? Colors.white.withValues(alpha: 0.75)
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, size: 17, color: p.inkMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            style: TextStyle(color: p.ink, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: l.addTagHint,
                              hintStyle:
                                  TextStyle(color: p.inkMuted, fontSize: 13),
                              isDense: true,
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: _searchCtrl.clear,
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: p.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Multi-select tag cloud with scrollbar gutter padding
              if (visibleTags.isNotEmpty) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 132),
                  child: ScrollbarTheme(
                    data: const ScrollbarThemeData(
                      crossAxisMargin: 5,
                      radius: Radius.circular(8),
                      thickness: WidgetStatePropertyAll(4),
                    ),
                    child: DiarySilkyScroll.vertical(
                      builder: (ctx, controller, physics, _) =>
                          SingleChildScrollView(
                        controller: controller,
                        physics: physics,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tag in visibleTags)
                              _buildTagChip(p, tag, isPersian),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Matching entries list (scrollbar sits cleanly in the 20px outer gutter)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: _loading
                    ? const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _matchingEntries.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 24,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.filter_list_off_rounded,
                                  size: 28,
                                  color: p.inkMuted.withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  l.searchNoResults,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ScrollbarTheme(
                            data: const ScrollbarThemeData(
                              crossAxisMargin: 5,
                              radius: Radius.circular(8),
                              thickness: WidgetStatePropertyAll(5),
                            ),
                            child: DiarySilkyScroll.vertical(
                              builder: (ctx, controller, physics, _) =>
                                  ListView.separated(
                                controller: controller,
                                physics: physics,
                                shrinkWrap: true,
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  20,
                                  0,
                                  20,
                                  0,
                                ),
                                itemCount: _matchingEntries.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final entry = _matchingEntries[idx];
                                  return _buildEntryTile(p, entry, isPersian);
                                },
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

  Widget _buildTagChip(DiaryPalette p, String tag, bool isPersian) {
    final active = _isTagSelected(tag);
    final coCount = _coOccurrenceCounts[tag.toLowerCase()] ?? 0;
    final hasNoOverlap = _selectedTags.isNotEmpty && !active && coCount == 0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Opacity(
        opacity: hasNoOverlap ? 0.42 : 1.0,
        child: LiquidSpringInteraction(
          onTap: () => _toggleTag(tag),
          borderRadius: BorderRadius.circular(14),
          inflateOnPress: true,
          scaleDelta: 0.06,
          maxDragOffset: 2.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: active
                  ? p.accent.withValues(alpha: p.isLight ? 0.20 : 0.30)
                  : (p.isLight
                      ? Colors.white.withValues(alpha: 0.50)
                      : Colors.white.withValues(alpha: 0.08)),
              border: Border.all(
                color: active
                    ? p.accent
                    : (p.isLight
                        ? Colors.white.withValues(alpha: 0.75)
                        : Colors.white.withValues(alpha: 0.16)),
                width: active ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) ...[
                  Icon(Icons.check_rounded, size: 13.5, color: p.accent),
                  const SizedBox(width: 4),
                ],
                Text(
                  '#$tag',
                  style: TextStyle(
                    color: active ? p.accent : p.ink,
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                if (!_loading && !active && coCount > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: p.inkMuted.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      _formatNumber(coCount, isPersian),
                      style: TextStyle(
                        color: p.inkMuted,
                        fontSize: 10.5,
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
  }

  Widget _buildEntryTile(DiaryPalette p, DiaryEntry entry, bool isPersian) {
    final mood = entry.mood;
    final accent = mood?.iconColorFor(p.isLight) ?? p.accent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: LiquidSpringInteraction(
        onTap: () => Navigator.of(context).pop(entry.dateKey),
        borderRadius: BorderRadius.circular(18),
        inflateOnPress: false,
        scaleDelta: -0.02,
        maxDragOffset: 2.5,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: p.isLight
                ? Colors.white.withValues(alpha: 0.56)
                : Colors.white.withValues(alpha: 0.08),
            border: Border.all(
              color: p.isLight
                  ? Colors.white.withValues(alpha: 0.78)
                  : Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  mood?.icon ?? Icons.event_note_rounded,
                  color: accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DiaryDateKey.formatReadable(
                        entry.dateKey,
                        isPersian: isPersian,
                      ),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (entry.title.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        entry.title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.inkMuted, fontSize: 12.5),
                      ),
                    ],
                    if (entry.tags.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          for (final tag in entry.tags)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: _isTagSelected(tag)
                                    ? p.accent.withValues(
                                        alpha: p.isLight ? 0.18 : 0.28,
                                      )
                                    : p.inkMuted.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                '#$tag',
                                style: TextStyle(
                                  color: _isTagSelected(tag)
                                      ? p.accent
                                      : p.inkMuted,
                                  fontSize: 10.5,
                                  fontWeight: _isTagSelected(tag)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: p.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}