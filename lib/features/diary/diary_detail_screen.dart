import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' as ui;
import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    hide LiquidGlassScope;
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/diary_silky_scroll.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_scroll_edge_fade.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
import '../../core/widgets/thanos_snap_deletable.dart';
import '../../data/services/daily_reminder_service.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/diary_entry.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/models/mood.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/l10n_extension.dart';
import '../editor/diary_document_codec.dart';
import '../editor/diary_editor_toolbar.dart';
import '../editor/diary_rich_editor.dart';
import '../home/widgets/tag_explorer_sheet.dart';
import '../markdown/diary_markdown_renderer.dart';
import '../media/siri_voice_recorder_sheet.dart';

class DiaryDetailScreen extends StatefulWidget {
  final String dateKey;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final DailyReminderService? reminderService;
  final ValueChanged<String>? onTagSelected;

  const DiaryDetailScreen({
    super.key,
    required this.dateKey,
    required this.repository,
    required this.vaultService,
    this.reminderService,
    this.onTagSelected,
  });

  @override
  State<DiaryDetailScreen> createState() => _DiaryDetailScreenState();
}

class _DiaryDetailScreenState extends State<DiaryDetailScreen>
    with WidgetsBindingObserver {
  static const int _maxTagsPerDay = 5;

  final _titleController = TextEditingController();
  final _tagController = TextEditingController();
  final _tagFocusNode = FocusNode();
  final _editorFocusNode = FocusNode();
  final _listScrollController = ScrollController();
  final _viewportKey = GlobalKey();
  final _editorCardKey = GlobalKey();
  final _pageSnapCtrl = ThanosSnapController();
  late quill.QuillController _quillController;

  ui.FlutterView? _view;
  double _lastViewInsetBottom = 0.0;
  int _lastQuillDocLength = 0;
  int _lastQuillSelectionOffset = -1;
  bool _scrollScheduled = false;
  bool _pendingPullToTop = false;
  bool _pendingInstantScroll = false;

  DiaryEntry? _entry;
  DiaryMood _selectedMood = DiaryMood.neutral;
  bool _userChangedMood = false;
  Offset _moodTapOrigin = const Offset(0.5, 0.18);
  List<String> _tags = [];
  List<String> _allKnownTags = [];
  String _tagQuery = '';
  String _cachedMarkdown = '';
  bool _hasSavedEntry = false;
  bool _isEditing = false;
  bool _isFocusMode = false;
  bool _isDeleted = false;
  bool _loading = true;
  bool _initialized = false;
  bool _isRtl = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _quillController = quill.QuillController.basic();
    _quillController.addListener(_onQuillChanged);
    _tagController.addListener(_onTagInputChanged);
    _tagFocusNode.addListener(_onTagFocusChanged);
    _editorFocusNode.addListener(_onEditorFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.maybeOf(context);
    _lastViewInsetBottom = _currentViewInsetBottom();
    _isRtl = Directionality.of(context) == TextDirection.rtl;
    if (!_initialized) {
      _initialized = true;
      _loadEntry();
    }
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final nextInset = _currentViewInsetBottom();
    final keyboardGrew = nextInset > _lastViewInsetBottom + 1.0;
    final wasClosed = _lastViewInsetBottom < 20.0;
    _lastViewInsetBottom = nextInset;

    if (keyboardGrew && _isEditing && _editorFocusNode.hasFocus) {
      _scheduleEnsureCaretVisible(instant: true, pullToTop: wasClosed);
    }
  }

  double _currentViewInsetBottom() {
    final view = _view;
    if (view == null || view.devicePixelRatio <= 0) return 0.0;
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tagController.removeListener(_onTagInputChanged);
    _tagFocusNode.removeListener(_onTagFocusChanged);
    _editorFocusNode.removeListener(_onEditorFocusChanged);
    _quillController.removeListener(_onQuillChanged);
    _titleController.dispose();
    _tagController.dispose();
    _tagFocusNode.dispose();
    _editorFocusNode.dispose();
    _listScrollController.dispose();
    _quillController.dispose();
    super.dispose();
  }

  void _onEditorFocusChanged() {
    if (!mounted) return;
    if (_isEditing && _editorFocusNode.hasFocus) {
      _scheduleEnsureCaretVisible(pullToTop: true);
    }
  }

  void _onQuillChanged() {
    if (!mounted || !_isEditing || !_editorFocusNode.hasFocus) return;
    final docLen = _quillController.document.length;
    final selOffset = _quillController.selection.extentOffset;
    if (docLen == _lastQuillDocLength &&
        selOffset == _lastQuillSelectionOffset) {
      return;
    }
    _lastQuillDocLength = docLen;
    _lastQuillSelectionOffset = selOffset;
    _scheduleEnsureCaretVisible();
  }

  void _scheduleEnsureCaretVisible({
    bool instant = false,
    bool pullToTop = false,
  }) {
    if (pullToTop) _pendingPullToTop = true;
    if (instant) _pendingInstantScroll = true;
    if (_scrollScheduled) return;
    _scrollScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      final doPullToTop = _pendingPullToTop;
      final doInstant = _pendingInstantScroll;
      _pendingPullToTop = false;
      _pendingInstantScroll = false;

      if (!mounted || !_isEditing || !_editorFocusNode.hasFocus) return;
      _ensureCaretVisibleNow(instant: doInstant, pullToTop: doPullToTop);
    });
  }

  void _ensureCaretVisibleNow({
    required bool instant,
    required bool pullToTop,
  }) {
    if (!_listScrollController.hasClients) return;
    final viewportBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final editorBox =
        _editorCardKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null ||
        !viewportBox.hasSize ||
        editorBox == null ||
        !editorBox.hasSize) {
      return;
    }

    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final viewportHeight = viewportBox.size.height;

    final visibleTop = viewportTop + topInset + 120.0;
    final visibleBottom = viewportTop + viewportHeight - (bottomInset + 92.0);
    if (visibleBottom <= visibleTop + 40.0) return;

    final editorTopGlobal = editorBox.localToGlobal(Offset.zero).dy;
    final caretYInCard = _estimateCaretYInEditorCard(
      editorBox.size.width,
      editorBox.size.height,
    );

    final current = _listScrollController.offset;
    final maxScroll = _listScrollController.position.maxScrollExtent;
    double target = current;

    if (pullToTop) {
      final shiftUp = editorTopGlobal - visibleTop;
      if (shiftUp > 8.0) {
        target = (current + shiftUp).clamp(0.0, maxScroll);
      }
    }

    final appliedShift = target - current;
    final projCaretTop = (editorTopGlobal + caretYInCard - 28.0) - appliedShift;
    final projCaretBottom =
        (editorTopGlobal + caretYInCard + 36.0) - appliedShift;

    if (projCaretBottom > visibleBottom) {
      target = (target + (projCaretBottom - visibleBottom)).clamp(
        0.0,
        maxScroll,
      );
    } else if (projCaretTop < visibleTop) {
      target = (target - (visibleTop - projCaretTop)).clamp(0.0, maxScroll);
    }

    if ((target - current).abs() < 2.0) return;

    if (instant) {
      _listScrollController.jumpTo(target);
    } else {
      _listScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    }
  }

  double _estimateCaretYInEditorCard(
    double cardWidth,
    double actualCardHeight,
  ) {
    final doc = _quillController.document;
    final docLen = doc.length;
    if (docLen <= 0) return 96.0;

    final sel = _quillController.selection;
    final rawOffset = sel.isValid ? sel.extentOffset : (docLen - 1);
    final caretOffset = rawOffset.clamp(0, (docLen - 1).clamp(0, docLen));
    final charsPerLine = ((cardWidth - 36.0) / 8.2).clamp(18.0, 90.0);

    double contentY = 0.0;
    int pos = 0;
    int currentLineChars = 0;
    double currentLineHeight = 26.0;
    bool reachedCaret = false;
    bool sawTrailingNewline = false;

    for (final op in doc.toDelta().toList()) {
      if (!op.isInsert) continue;
      final data = op.data;
      final headerRaw = op.attributes?['header'];
      final headerLvl = headerRaw is int
          ? headerRaw
          : int.tryParse(headerRaw?.toString() ?? '');
      final segLineHeight = switch (headerLvl) {
        1 => 34.0,
        2 => 29.0,
        3 => 26.5,
        _ => 26.0,
      };

      if (data is String) {
        if (reachedCaret) {
          final nlIdx = data.indexOf('\n');
          if (nlIdx != -1 && (pos + nlIdx) < (docLen - 1)) {
            sawTrailingNewline = true;
            break;
          }
          pos += data.length;
          continue;
        }

        for (int i = 0; i < data.length; i++) {
          if (pos >= caretOffset) {
            reachedCaret = true;
            final nlIdx = data.indexOf('\n', i);
            if (nlIdx != -1 && (pos + (nlIdx - i)) < (docLen - 1)) {
              sawTrailingNewline = true;
            }
            break;
          }
          if (data[i] == '\n') {
            final wrapped = (currentLineChars / charsPerLine).ceil().clamp(
              1,
              20,
            );
            final h = headerLvl != null ? segLineHeight : currentLineHeight;
            contentY += wrapped * h + 6.0;
            currentLineChars = 0;
            currentLineHeight = 26.0;
          } else {
            currentLineChars++;
            if (segLineHeight > currentLineHeight) {
              currentLineHeight = segLineHeight;
            }
          }
          pos++;
        }
      } else if (data is Map) {
        if (reachedCaret) {
          sawTrailingNewline = true;
          break;
        }
        final raw = (data['custom'] ?? data).toString();
        if (raw.contains(DiaryDocumentCodec.alertEmbedKey)) {
          contentY += 112.0;
        } else if (raw.contains(DiaryDocumentCodec.dividerEmbedKey)) {
          contentY += 29.0;
        } else {
          contentY += 78.0;
        }
        currentLineChars = 0;
        currentLineHeight = 26.0;
        pos += 1;
        if (pos >= caretOffset) {
          reachedCaret = true;
        }
      }
    }

    final activeWrapped = (currentLineChars / charsPerLine).ceil().clamp(1, 20);
    contentY += activeWrapped * currentLineHeight;

    if (!sawTrailingNewline && actualCardHeight > 382.0) {
      return (actualCardHeight - 28.0).clamp(96.0, actualCardHeight);
    }

    final maxSafe = (actualCardHeight - 16.0).clamp(96.0, actualCardHeight);
    return (96.0 + contentY).clamp(96.0, maxSafe);
  }

  void _onTagInputChanged() {
    final next = _normalizeTagText(_tagController.text);
    if (next != _tagQuery && mounted) {
      setState(() => _tagQuery = next);
    }
  }

  void _onTagFocusChanged() {
    if (mounted) setState(() {});
  }

  static String _normalizeTagText(String raw) {
    return raw
        .trim()
        .replaceAll('#', '')
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  List<String> _computeTagSuggestions() {
    if (_tags.length >= _maxTagsPerDay || _allKnownTags.isEmpty) {
      return const [];
    }
    final currentLower = _tags.map((e) => e.toLowerCase()).toSet();
    final available = _allKnownTags
        .where((t) => !currentLower.contains(t.toLowerCase()))
        .toList();
    if (available.isEmpty) return const [];
    final q = _tagQuery.toLowerCase();
    if (q.isEmpty) {
      return available.take(10).toList();
    }
    final prefixMatches = <String>[];
    final containsMatches = <String>[];
    for (final tag in available) {
      final lower = tag.toLowerCase();
      if (lower.startsWith(q)) {
        prefixMatches.add(tag);
      } else if (lower.contains(q)) {
        containsMatches.add(tag);
      }
    }
    return [...prefixMatches, ...containsMatches].take(10).toList();
  }

  void _hideKeyboard() {
    _tagFocusNode.unfocus();
    _editorFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
  }

  Future<void> _loadEntry() async {
    final existingFuture = widget.repository.getEntry(widget.dateKey);
    final allTagsFuture = widget.repository.getAllTags();

    final routeAnimation = ModalRoute.of(context)?.animation;
    if (routeAnimation != null && !routeAnimation.isCompleted) {
      final completer = Completer<void>();
      void listener(AnimationStatus status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          routeAnimation.removeStatusListener(listener);
          if (!completer.isCompleted) completer.complete();
        }
      }

      routeAnimation.addStatusListener(listener);
      await completer.future.timeout(
        const Duration(milliseconds: 320),
        onTimeout: () => routeAnimation.removeStatusListener(listener),
      );
    }

    final existing = await existingFuture;
    final allTags = await allTagsFuture;
    final entry = existing ?? DiaryEntry.empty(widget.dateKey);
    if (!mounted) return;

    final doc = DiaryDocumentCodec.fromMarkdown(
      entry.markdownContent,
      isRtl: _isRtl,
    );
    final oldController = _quillController;
    oldController.removeListener(_onQuillChanged);
    _quillController = quill.QuillController(
      document: doc,
      selection: TextSelection.collapsed(
        offset: (doc.length - 1).clamp(0, doc.length),
      ),
    );
    _lastQuillDocLength = doc.length;
    _lastQuillSelectionOffset = _quillController.selection.extentOffset;
    _quillController.addListener(_onQuillChanged);
    oldController.dispose();

    setState(() {
      _entry = entry;
      _hasSavedEntry = existing != null;
      _titleController.text = entry.title;
      _cachedMarkdown = entry.markdownContent;
      _selectedMood = entry.mood ?? DiaryMood.neutral;
      _userChangedMood = existing?.mood != null;
      _tags = List.of(entry.tags).take(_maxTagsPerDay).toList();
      _allKnownTags = allTags;
      _isEditing = existing == null;
      _loading = false;
    });
  }

  Future<void> _saveCurrentEntry() async {
    if (_isDeleted) return;
    final markdown = DiaryDocumentCodec.toMarkdown(
      _quillController.document,
      isRtl: _isRtl,
    );
    final title = _titleController.text.trim();

    final isCompletelyEmpty =
        title.isEmpty &&
        markdown.isEmpty &&
        !_userChangedMood &&
        _selectedMood == DiaryMood.neutral &&
        _tags.isEmpty;
    if (isCompletelyEmpty && !_hasSavedEntry) {
      await widget.vaultService.cleanupUnusedMediaForEntry(
        entryDateKey: widget.dateKey,
        markdownContent: '',
      );
      return;
    }

    final current = _entry ?? DiaryEntry.empty(widget.dateKey);
    final cappedTags = _tags.take(_maxTagsPerDay).toList();
    final updated = current.copyWith(
      title: title,
      markdownContent: markdown,
      mood: _selectedMood,
      tags: cappedTags,
    );
    await widget.repository.saveEntry(updated);
    await widget.vaultService.cleanupUnusedMediaForEntry(
      entryDateKey: widget.dateKey,
      markdownContent: markdown,
    );
    widget.reminderService?.syncDailyReminder();

    if (mounted) {
      setState(() {
        _entry = updated;
        _hasSavedEntry = true;
        _cachedMarkdown = markdown;
      });
    }
  }

  Future<T?> _showFittedSheet<T>({required WidgetBuilder builder}) {
    return showLiquidGlassModalSheet<T>(context: context, builder: builder);
  }

  Future<void> _confirmAndDeleteDay() async {
    _hideKeyboard();
    final p = context.palette;
    final l = context.l10n;

    final confirmed = await _showFittedSheet<bool>(
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: p.danger.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.trash,
                      color: p.danger,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l.deleteDayTitle,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l.deleteDayMessage,
                style: TextStyle(
                  color: p.inkMuted,
                  fontSize: 13.5,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(l.cancel),
                  ),
                  const SizedBox(width: 10),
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

    if (confirmed != true || !mounted) return;

    _isDeleted = true;
    _hideKeyboard();
    await widget.vaultService.deleteEntryAndAllMedia(widget.dateKey);
    widget.reminderService?.syncDailyReminder();

    if (mounted) {
      await _pageSnapCtrl.snap();
    }
  }

  void _enterEditMode({bool enableFocus = false}) {
    setState(() {
      _isEditing = true;
      if (enableFocus) _isFocusMode = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _editorFocusNode.requestFocus();
    });
  }

  Future<void> _finishEditing() async {
    _hideKeyboard();
    if (_tagController.text.trim().isNotEmpty) {
      _addTag(_tagController.text);
    }
    await _saveCurrentEntry();
    if (mounted) {
      setState(() {
        _isEditing = false;
        _isFocusMode = false;
      });
    }
  }

  void _toggleFocusMode() {
    if (!_isEditing) {
      _enterEditMode(enableFocus: true);
      return;
    }
    setState(() => _isFocusMode = !_isFocusMode);
  }

  void _playMoodHaptic(DiaryMood mood) {
    switch (mood) {
      case DiaryMood.joyful:
      case DiaryMood.excited:
      case DiaryMood.hopeful:
      case DiaryMood.inspired:
        HapticFeedback.lightImpact();
        Future<void>.delayed(
          const Duration(milliseconds: 70),
          HapticFeedback.selectionClick,
        );
      case DiaryMood.sad:
      case DiaryMood.tired:
      case DiaryMood.lonely:
        HapticFeedback.mediumImpact();
      case DiaryMood.angry:
      case DiaryMood.anxious:
        HapticFeedback.heavyImpact();
      case DiaryMood.calm:
      case DiaryMood.grateful:
      case DiaryMood.nostalgic:
      case DiaryMood.neutral:
        HapticFeedback.selectionClick();
    }
  }

  Future<void> _selectMood(DiaryMood mood, BuildContext chipContext) async {
    final screenSize = MediaQuery.sizeOf(context);
    final box = chipContext.findRenderObject() as RenderBox?;
    if (box != null &&
        box.hasSize &&
        screenSize.width > 0 &&
        screenSize.height > 0) {
      final centerGlobal = box.localToGlobal(box.size.center(Offset.zero));
      _moodTapOrigin = Offset(
        (centerGlobal.dx / screenSize.width).clamp(0.05, 0.95),
        (centerGlobal.dy / screenSize.height).clamp(0.05, 0.95),
      );
    }

    final nextMood = (_selectedMood == mood && mood != DiaryMood.neutral)
        ? DiaryMood.neutral
        : mood;

    _playMoodHaptic(nextMood);

    setState(() {
      _selectedMood = nextMood;
      _userChangedMood = true;
    });
    if (!_isEditing) {
      await _saveCurrentEntry();
    }
  }

  Future<void> _openTagDaysSheet(String tag, {dynamic morphAnchor}) async {
    _hideKeyboard();
    final allTags = await widget.repository.getAllTags();
    if (!mounted) return;
    final tagsList = allTags.contains(tag) ? allTags : [tag, ...allTags];

    final chosenDateKey = await TagExplorerSheet.show(
      context,
      repository: widget.repository,
      allTags: tagsList,
      initialSelectedTag: tag,
      morphFrom: morphAnchor,
    );

    if (chosenDateKey == null || chosenDateKey == widget.dateKey || !mounted) {
      return;
    }

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => DiaryDetailScreen(
          dateKey: chosenDateKey,
          repository: widget.repository,
          vaultService: widget.vaultService,
          reminderService: widget.reminderService,
          onTagSelected: widget.onTagSelected,
        ),
      ),
    );
  }

  Future<MediaAttachment?> _acquireMedia(MediaType type) async {
    final hadKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 50;
    _hideKeyboard();
    if (hadKeyboardOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return null;
    }

    final l = context.l10n;
    final isDesktop =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    MediaAttachment? result;

    switch (type) {
      case MediaType.audio:
        result = await SiriVoiceRecorderSheet.show(
          context,
          entryDateKey: widget.dateKey,
          vaultService: widget.vaultService,
        );
      case MediaType.image:
        final src = isDesktop
            ? ImageSource.gallery
            : await _pickCameraOrGallery(
                cameraLabel: l.mediaCaptureCamera,
                galleryLabel: l.mediaPickGallery,
              );
        if (src != null) {
          result = await widget.vaultService.captureOrPickImage(
            entryDateKey: widget.dateKey,
            source: src,
          );
        }
      case MediaType.video:
        final src = isDesktop
            ? ImageSource.gallery
            : await _pickCameraOrGallery(
                cameraLabel: l.mediaRecordVideo,
                galleryLabel: l.mediaPickGallery,
              );
        if (src != null) {
          result = await widget.vaultService.captureOrPickVideo(
            entryDateKey: widget.dateKey,
            source: src,
          );
        }
    }

    _hideKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hideKeyboard();
    });
    return result;
  }

  Future<void> _insertNewMedia(MediaType type) async {
    final attachment = await _acquireMedia(type);
    if (attachment == null || !mounted) return;
    DiaryRichEditor.insertMediaEmbed(_quillController, attachment);
    _hideKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hideKeyboard();
    });
  }

  Future<ImageSource?> _pickCameraOrGallery({
    required String cameraLabel,
    required String galleryLabel,
  }) async {
    _hideKeyboard();
    final p = context.palette;

    final selected = await _showFittedSheet<ImageSource>(
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SheetActionTile(
                icon: Icons.camera_alt_rounded,
                label: cameraLabel,
                accent: p.accent,
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const SizedBox(height: 8),
              _SheetActionTile(
                icon: Icons.photo_library_rounded,
                label: galleryLabel,
                accent: p.accentSecondary,
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    _hideKeyboard();
    return selected;
  }

  void _addTag(String raw) {
    if (_tags.length >= _maxTagsPerDay) {
      HapticFeedback.heavyImpact();
      _tagController.clear();
      return;
    }

    final normalized = _normalizeTagText(raw);
    if (normalized.isEmpty) {
      _tagController.clear();
      return;
    }

    String canonical = normalized;
    for (final existing in _allKnownTags) {
      if (existing.toLowerCase() == normalized.toLowerCase()) {
        canonical = existing;
        break;
      }
    }

    final alreadyAdded = _tags.any(
      (t) => t.toLowerCase() == canonical.toLowerCase(),
    );
    if (alreadyAdded) {
      _tagController.clear();
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _tags.add(canonical);
      if (!_allKnownTags.any(
        (t) => t.toLowerCase() == canonical.toLowerCase(),
      )) {
        _allKnownTags = [canonical, ..._allKnownTags];
      }
      _tagQuery = '';
    });
    _tagController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final hPad = screenWidth > 860 ? (screenWidth - 820) / 2 : 16.0;
    final headerPad = hPad > 16.0 ? hPad : 12.0;
    final toolbarPad = hPad > 16.0 ? hPad : 14.0;
    final showEditingChrome = _isEditing && !_loading;
    final listTopPadding = topInset + (showEditingChrome ? 120 : 66);
    final listBottomPadding = bottomInset + (showEditingChrome ? 132 : 32);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _isEditing && !_isDeleted) _saveCurrentEntry();
      },
      child: ThemeSwitchingArea(
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          body: GlassBackdropGroup.hoisted(
            backdrop: Stack(
              key: _viewportKey,
              fit: StackFit.expand,
              children: [
                AmbientGlassBackdrop(
                  mood: _selectedMood,
                  moodAccent: _selectedMood.color,
                  touchOrigin: _moodTapOrigin,
                  isFocusMode: _isFocusMode,
                ),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else
                  ThanosSnapDeletable(
                    controller: _pageSnapCtrl,
                    shrinkAfter: false,
                    onCompleted: () => Navigator.of(context).pop(true),
                    child: DiarySilkyScroll.vertical(
                      controller: _listScrollController,
                      builder: (ctx, controller, physics, _) => ListView(
                        controller: controller,
                        physics: physics,
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          listTopPadding,
                          hPad,
                          listBottomPadding,
                        ),
                        children: [
                          AnimatedSize(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: _isFocusMode
                                ? const SizedBox.shrink()
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildMoodStrip(context, p),
                                      const SizedBox(height: 12),
                                      _buildTagsSection(context, p, l),
                                      const SizedBox(height: 14),
                                    ],
                                  ),
                          ),
                          if (_isEditing)
                            KeyedSubtree(
                              key: _editorCardKey,
                              child: DiaryRichEditor(
                                titleController: _titleController,
                                quillController: _quillController,
                                editorFocusNode: _editorFocusNode,
                                repository: widget.repository,
                                vaultService: widget.vaultService,
                                onReplaceMedia: (type) => _acquireMedia(type),
                              ),
                            )
                          else
                            _buildReaderCard(p, l),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LiquidScrollEdgeFade(
                    isTop: true,
                    height: topInset + (showEditingChrome ? 116 : 68),
                    moodAccent: _selectedMood.color,
                  ),
                ),
                if (showEditingChrome)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: LiquidScrollEdgeFade(
                      isTop: false,
                      height: bottomInset + 72,
                      moodAccent: _selectedMood.color,
                    ),
                  ),
              ],
            ),
            overlay: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: topInset + 10,
                  left: 0,
                  right: 0,
                  child: LiquidGlassScope(
                    quality: GlassQuality.standard,
                    useBackdropGroup: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildFixedHeader(context, p, l, headerPad),
                        if (showEditingChrome)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              toolbarPad,
                              8,
                              toolbarPad,
                              0,
                            ),
                            child: LiquidGlassSurface(
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              child: DiaryEditorToolbar(
                                controller: _quillController,
                                focusNode: _editorFocusNode,
                                onInsertDivider: () =>
                                    DiaryRichEditor.insertDivider(
                                      _quillController,
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (showEditingChrome)
                  Positioned(
                    bottom: bottomInset + 10,
                    left: 16,
                    right: 16,
                    child: _buildBottomMediaDock(p, l),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFixedHeader(
    BuildContext context,
    DiaryPalette p,
    dynamic l,
    double horizontalPadding,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        children: [
          if (!_isEditing) ...[
            LiquidGlassIconButton(
              size: 40,
              iconSize: 19,
              icon: Icons.arrow_back_rounded,
              iconColor: p.ink,
              onTap: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: LiquidGlassSurface(
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                DiaryDateKey.formatReadable(
                  widget.dateKey,
                  isPersian: context.isPersian,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!_isEditing && _hasSavedEntry) ...[
            LiquidGlassIconButton(
              size: 40,
              iconSize: 19,
              tooltip: l.deleteDayTooltip,
              icon: CupertinoIcons.trash,
              iconColor: p.danger,
              onTap: _confirmAndDeleteDay,
            ),
            const SizedBox(width: 6),
          ],
          LiquidGlassIconButton(
            size: 40,
            iconSize: 19,
            tooltip: _isFocusMode ? l.exitFocusModeTooltip : l.focusModeTooltip,
            icon: _isFocusMode
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            iconColor: _isFocusMode ? p.accent : p.ink,
            tint: _isFocusMode ? p.accent : null,
            onTap: _toggleFocusMode,
          ),
          if (_isEditing) ...[
            const SizedBox(width: 6),
            LiquidGlassSurface(
              borderRadius: 22,
              tintOverride: p.accent,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              stretchOnTouch: true,
              inflateOnTouch: true,
              onTap: _finishEditing,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 17, color: p.accent),
                  const SizedBox(width: 4),
                  Text(
                    l.readMode,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMoodStrip(BuildContext context, DiaryPalette p) {
    return SizedBox(
      height: 46,
      child: DiarySilkyScroll.horizontal(
        builder: (ctx, controller, physics, _) => ListView.separated(
          controller: controller,
          physics: physics,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: DiaryMood.values.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, idx) {
            final mood = DiaryMood.values[idx];
            final active = _selectedMood == mood;
            return Builder(
              builder: (chipCtx) => LiquidGlassSurface.card(
                borderRadius: 18,
                tintOverride: active ? mood.color : null,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                stretchOnTouch: true,
                onTap: () => _selectMood(mood, chipCtx),
                child: Row(
                  children: [
                    Icon(
                      mood.icon,
                      size: 17,
                      color: mood.iconColorFor(p.isLight),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      mood.localizedLabel(context),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTagsSection(BuildContext context, DiaryPalette p, dynamic l) {
    final isPersian = context.isPersian;
    final canAddMoreTags = _tags.length < _maxTagsPerDay;
    final quotaText = isPersian
        ? DiaryDateKey.toPersianDigits('${_tags.length}/$_maxTagsPerDay')
        : '${_tags.length}/$_maxTagsPerDay';

    final suggestions = _isEditing
        ? _computeTagSuggestions()
        : const <String>[];
    final showSuggestions =
        _isEditing && canAddMoreTags && suggestions.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final tag in _tags)
              _SnappableTagChip(
                key: ValueKey('tag_$tag'),
                tag: tag,
                isEditing: _isEditing,
                palette: p,
                onTap: _isEditing
                    ? null
                    : (anchor) => _openTagDaysSheet(tag, morphAnchor: anchor),
                onDelete: () => setState(() => _tags.remove(tag)),
              ),
            if (_isEditing && canAddMoreTags)
              LiquidGlassSurface.hero(
                borderRadius: 15,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 116,
                      child: TextField(
                        controller: _tagController,
                        focusNode: _tagFocusNode,
                        onSubmitted: _addTag,
                        style: TextStyle(color: p.ink, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: l.addTagHint,
                          hintStyle: TextStyle(
                            color: p.inkMuted,
                            fontSize: 12.5,
                          ),
                          isDense: true,
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _addTag(_tagController.text),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 14,
                          color: p.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      quotaText,
                      style: TextStyle(
                        color: p.inkMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else if (_isEditing && !canAddMoreTags)
              LiquidGlassSurface.hero(
                borderRadius: 14,
                tintOverride: p.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 13.5,
                      color: p.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      quotaText,
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !showSuggestions
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    height: 32,
                    child: DiarySilkyScroll.horizontal(
                      builder: (ctx, controller, physics, _) =>
                          ListView.separated(
                            controller: controller,
                            physics: physics,
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            itemCount: suggestions.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 6),
                            itemBuilder: (_, idx) {
                              final suggestion = suggestions[idx];
                              final isMatchingQuery = _tagQuery.isNotEmpty;
                              return LiquidSpringInteraction(
                                onTap: () => _addTag(suggestion),
                                borderRadius: BorderRadius.circular(12),
                                inflateOnPress: true,
                                scaleDelta: 0.06,
                                maxDragOffset: 2.0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: isMatchingQuery
                                        ? p.accent.withValues(
                                            alpha: p.isLight ? 0.16 : 0.24,
                                          )
                                        : (p.isLight
                                              ? Colors.white.withValues(
                                                  alpha: 0.46,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: 0.07,
                                                )),
                                    border: Border.all(
                                      color: isMatchingQuery
                                          ? p.accent.withValues(alpha: 0.55)
                                          : (p.isLight
                                                ? Colors.white.withValues(
                                                    alpha: 0.72,
                                                  )
                                                : Colors.white.withValues(
                                                    alpha: 0.15,
                                                  )),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 12.5,
                                        color: isMatchingQuery
                                            ? p.accent
                                            : p.inkMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '#$suggestion',
                                        style: TextStyle(
                                          color: isMatchingQuery
                                              ? p.accent
                                              : p.ink,
                                          fontSize: 11.5,
                                          fontWeight: isMatchingQuery
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildReaderCard(DiaryPalette p, dynamic l) {
    final hasContent =
        _titleController.text.trim().isNotEmpty ||
        _cachedMarkdown.trim().isNotEmpty;

    return LiquidGlassSurface.card(
      borderRadius: 26,
      padding: const EdgeInsets.all(20),
      stretchOnTouch: true,
      onTap: () => _enterEditMode(),
      child: !hasContent
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: Text(
                l.emptyEntryPrompt,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.inkMuted, fontSize: 14),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_titleController.text.trim().isNotEmpty) ...[
                  Text(
                    _titleController.text.trim(),
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                DiaryMarkdownRenderer(
                  markdown: _cachedMarkdown,
                  repository: widget.repository,
                  vaultService: widget.vaultService,
                  selectable: false,
                ),
              ],
            ),
    );
  }

  Widget _buildBottomMediaDock(DiaryPalette p, dynamic l) {
    return Center(
      child: LiquidGlassScope(
        quality: GlassQuality.standard,
        useBackdropGroup: false,
        child: LiquidGlassPillGroup(
          variant: GlassVariant.regular,
          quality: GlassQuality.standard,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DockGlassButton(
                icon: Icons.photo_camera_rounded,
                label: l.mediaInsertImage,
                onTap: () => _insertNewMedia(MediaType.image),
              ),
              const SizedBox(width: 6),
              _DockGlassButton(
                icon: Icons.videocam_rounded,
                label: l.mediaInsertVideo,
                onTap: () => _insertNewMedia(MediaType.video),
              ),
              const SizedBox(width: 6),
              _DockGlassButton(
                icon: Icons.mic_rounded,
                label: l.mediaInsertAudio,
                tint: p.accent,
                onTap: () => _insertNewMedia(MediaType.audio),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SnappableTagChip extends StatefulWidget {
  final String tag;
  final bool isEditing;
  final DiaryPalette palette;
  final Function(dynamic)? onTap;
  final VoidCallback onDelete;

  const _SnappableTagChip({
    super.key,
    required this.tag,
    required this.isEditing,
    required this.palette,
    this.onTap,
    required this.onDelete,
  });

  @override
  State<_SnappableTagChip> createState() => _SnappableTagChipState();
}

class _SnappableTagChipState extends State<_SnappableTagChip> {
  final ThanosSnapController _snapCtrl = ThanosSnapController();

  @override
  Widget build(BuildContext context) {
    return ThanosSnapDeletable(
      controller: _snapCtrl,
      onCompleted: widget.onDelete,
      child: LiquidGlassSurface.hero(
        borderRadius: 15,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        stretchOnTouch: true,
        onTap: widget.isEditing ? null : () => widget.onTap?.call(null),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '#${widget.tag}',
              style: TextStyle(
                color: widget.palette.accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (widget.isEditing) ...[
              const SizedBox(width: 5),
              GestureDetector(
                onTap: () => _snapCtrl.snap(),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: widget.palette.inkMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DockGlassButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? tint;
  final VoidCallback onTap;

  const _DockGlassButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LiquidGlassSurface.grouped(
      borderRadius: 22,
      tintOverride: tint,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: p.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: p.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  const _SheetActionTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LiquidSpringInteraction(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      inflateOnPress: false,
      scaleDelta: -0.02,
      maxDragOffset: 3.0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.isLight
              ? Colors.white.withValues(alpha: 0.48)
              : Colors.white.withValues(alpha: 0.08),
          border: Border.all(
            color: p.isLight
                ? Colors.white.withValues(alpha: 0.72)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.inkMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
