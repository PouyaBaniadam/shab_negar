import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../core/theme/diary_palette.dart';
import '../../../core/utils/jalali_calendar_helper.dart';
import '../../../core/widgets/diary_silky_scroll.dart';
import '../../../core/widgets/liquid_glass_surface.dart';
import '../../../core/widgets/liquid_spring_interaction.dart';
import '../../../domain/models/diary_entry.dart';
import '../../../domain/repositories/i_diary_repository.dart';
import '../../../l10n/l10n_extension.dart';

class TagExplorerSheet extends StatefulWidget {
  final IDiaryRepository repository;
  final List<String> allTags;
  final String? initialSelectedTag;

  const TagExplorerSheet({
    super.key,
    required this.repository,
    required this.allTags,
    this.initialSelectedTag,
  });

  static Future<String?> show(
    BuildContext context, {
    required IDiaryRepository repository,
    required List<String> allTags,
    String? initialSelectedTag,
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
      ),
    );
  }

  @override
  State<TagExplorerSheet> createState() => _TagExplorerSheetState();
}

class _TagExplorerSheetState extends State<TagExplorerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _selectedTag;
  List<DiaryEntry> _matchingEntries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedTag =
        widget.initialSelectedTag ??
        (widget.allTags.isNotEmpty ? widget.allTags.first : null);
    _searchCtrl.addListener(_onSearchChanged);
    _loadEntriesForTag(_selectedTag);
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
    setState(() {
      _searchQuery = q;
      final filtered = _filteredTags;
      if (filtered.isNotEmpty && !filtered.contains(_selectedTag)) {
        _selectedTag = filtered.first;
        _loadEntriesForTag(_selectedTag);
      }
    });
  }

  List<String> get _filteredTags {
    if (_searchQuery.isEmpty) return widget.allTags;
    return widget.allTags
        .where((t) => t.toLowerCase().contains(_searchQuery))
        .toList();
  }

  Future<void> _loadEntriesForTag(String? tag) async {
    if (tag == null) {
      setState(() {
        _matchingEntries = const [];
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);
    final entries = await widget.repository.getAllEntries(tagFilter: tag);
    if (!mounted) return;
    setState(() {
      _matchingEntries = entries;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final isPersian = context.isPersian;
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.38;
    final visibleTags = _filteredTags;

    final countStr = isPersian
        ? DiaryDateKey.toPersianDigits('${_matchingEntries.length}')
        : '${_matchingEntries.length}';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                  if (_selectedTag != null && !_loading)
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
              const SizedBox(height: 12),
              if (widget.allTags.length > 5) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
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
                            hintStyle: TextStyle(
                              color: p.inkMuted,
                              fontSize: 13,
                            ),
                            isDense: true,
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: _searchCtrl.clear,
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: p.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (visibleTags.isNotEmpty) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 112),
                  child: DiarySilkyScroll.vertical(
                    builder: (ctx, controller, physics, _) =>
                        SingleChildScrollView(
                          controller: controller,
                          physics: physics,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final tag in visibleTags)
                                Builder(
                                  builder: (_) {
                                    final active = tag == _selectedTag;
                                    return LiquidSpringInteraction(
                                      onTap: () {
                                        if (_selectedTag == tag) return;
                                        setState(() => _selectedTag = tag);
                                        _loadEntriesForTag(tag);
                                      },
                                      borderRadius: BorderRadius.circular(14),
                                      inflateOnPress: true,
                                      scaleDelta: 0.06,
                                      maxDragOffset: 2.5,
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          color: active
                                              ? p.accent.withValues(
                                                  alpha: p.isLight
                                                      ? 0.20
                                                      : 0.30,
                                                )
                                              : (p.isLight
                                                    ? Colors.white.withValues(
                                                        alpha: 0.50,
                                                      )
                                                    : Colors.white.withValues(
                                                        alpha: 0.08,
                                                      )),
                                          border: Border.all(
                                            color: active
                                                ? p.accent
                                                : (p.isLight
                                                      ? Colors.white.withValues(
                                                          alpha: 0.75,
                                                        )
                                                      : Colors.white.withValues(
                                                          alpha: 0.16,
                                                        )),
                                            width: active ? 1.4 : 1.0,
                                          ),
                                        ),
                                        child: Text(
                                          '#$tag',
                                          style: TextStyle(
                                            color: active ? p.accent : p.ink,
                                            fontSize: 13,
                                            fontWeight: active
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _matchingEntries.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          l.dateJumpNoEntry,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.inkMuted, fontSize: 13.5),
                        ),
                      )
                    : DiarySilkyScroll.vertical(
                        builder: (ctx, controller, physics, _) =>
                            ListView.separated(
                              controller: controller,
                              physics: physics,
                              shrinkWrap: true,
                              itemCount: _matchingEntries.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final entry = _matchingEntries[idx];
                                final mood = entry.mood;
                                final accent =
                                    mood?.iconColorFor(p.isLight) ?? p.accent;

                                return LiquidSpringInteraction(
                                  onTap: () =>
                                      Navigator.of(context).pop(entry.dateKey),
                                  borderRadius: BorderRadius.circular(18),
                                  inflateOnPress: false,
                                  scaleDelta: -0.02,
                                  maxDragOffset: 2.5,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      color: p.isLight
                                          ? Colors.white.withValues(alpha: 0.56)
                                          : Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                      border: Border.all(
                                        color: p.isLight
                                            ? Colors.white.withValues(
                                                alpha: 0.78,
                                              )
                                            : Colors.white.withValues(
                                                alpha: 0.15,
                                              ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: accent.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                          child: Icon(
                                            mood?.icon ??
                                                Icons.event_note_rounded,
                                            color: accent,
                                            size: 19,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                              if (entry.title
                                                  .trim()
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  entry.title.trim(),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: p.inkMuted,
                                                    fontSize: 12.5,
                                                  ),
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
                                );
                              },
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
