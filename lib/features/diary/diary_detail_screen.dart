import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' hide LiquidGlassScope;
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_scroll_edge_fade.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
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

class _DiaryDetailScreenState extends State<DiaryDetailScreen> {
  final _titleController = TextEditingController();
  final _tagController = TextEditingController();
  final _editorFocusNode = FocusNode();
  late quill.QuillController _quillController;

  DiaryEntry? _entry;
  DiaryMood? _selectedMood;
  Offset _moodTapOrigin = const Offset(0.5, 0.18);
  List<String> _tags = [];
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
    _quillController = quill.QuillController.basic();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isRtl = Directionality.of(context) == TextDirection.rtl;
    if (!_initialized) {
      _initialized = true;
      _loadEntry();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _tagController.dispose();
    _editorFocusNode.dispose();
    _quillController.dispose();
    super.dispose();
  }

  void _hideKeyboard() {
    _editorFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
  }

  Future<void> _loadEntry() async {
    final existing = await widget.repository.getEntry(widget.dateKey);
    final entry = existing ?? DiaryEntry.empty(widget.dateKey);
    if (!mounted) return;

    final doc = DiaryDocumentCodec.fromMarkdown(
      entry.markdownContent,
      isRtl: _isRtl,
    );
    final oldController = _quillController;
    _quillController = quill.QuillController(
      document: doc,
      selection: TextSelection.collapsed(
        offset: (doc.length - 1).clamp(0, doc.length),
      ),
    );
    oldController.dispose();

    setState(() {
      _entry = entry;
      _hasSavedEntry = existing != null;
      _titleController.text = entry.title;
      _cachedMarkdown = entry.markdownContent;
      _selectedMood = entry.mood;
      _tags = List.of(entry.tags);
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

    final isCompletelyEmpty = title.isEmpty &&
        markdown.isEmpty &&
        _selectedMood == null &&
        _tags.isEmpty;
    if (isCompletelyEmpty && !_hasSavedEntry) {
      await widget.vaultService.cleanupUnusedMediaForEntry(
        entryDateKey: widget.dateKey,
        markdownContent: '',
      );
      return;
    }

    final current = _entry ?? DiaryEntry.empty(widget.dateKey);
    final updated = current.copyWith(
      title: title,
      markdownContent: markdown,
      mood: _selectedMood,
      clearMood: _selectedMood == null,
      tags: _tags,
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

  Future<T?> _showFittedMorphSheet<T>({
    required WidgetBuilder builder,
    dynamic morphAnchor,
  }) {
    return showLiquidGlassModalSheet<T>(
      context: context,
      morphFrom: morphAnchor,
      detents: const {GlassSheetDetent.fitted},
      builder: builder,
    );
  }

  Future<void> _confirmAndDeleteDay({dynamic morphAnchor}) async {
    _hideKeyboard();
    final p = context.palette;
    final l = context.l10n;

    final confirmed = await _showFittedMorphSheet<bool>(
      morphAnchor: morphAnchor,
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
                    child: Icon(CupertinoIcons.trash, color: p.danger, size: 19),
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
      Navigator.of(context).pop(true);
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

  void _playMoodHaptic(DiaryMood? mood) {
    if (mood == null) {
      HapticFeedback.selectionClick();
      return;
    }
    switch (mood) {
      case DiaryMood.joyful:
      case DiaryMood.excited:
        HapticFeedback.lightImpact();
        Future<void>.delayed(
          const Duration(milliseconds: 70),
          HapticFeedback.selectionClick,
        );
      case DiaryMood.sad:
      case DiaryMood.tired:
        HapticFeedback.mediumImpact();
      case DiaryMood.angry:
      case DiaryMood.anxious:
        HapticFeedback.heavyImpact();
      case DiaryMood.calm:
      case DiaryMood.grateful:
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

    final nextMood = _selectedMood == mood ? null : mood;
    _playMoodHaptic(nextMood);

    setState(() {
      _selectedMood = nextMood;
    });
    if (!_isEditing) {
      await _saveCurrentEntry();
    }
  }

  Future<MediaAttachment?> _acquireMedia(
      MediaType type, {
        dynamic morphAnchor,
      }) async {
    _hideKeyboard();
    final l = context.l10n;
    MediaAttachment? result;

    switch (type) {
      case MediaType.audio:
        result = await _showFittedMorphSheet<MediaAttachment>(
          morphAnchor: morphAnchor,
          builder: (_) => SiriVoiceRecorderSheet(
            entryDateKey: widget.dateKey,
            vaultService: widget.vaultService,
            insideGlassSheet: true,
          ),
        );
      case MediaType.image:
        final src = await _pickCameraOrGallery(
          cameraLabel: l.mediaCaptureCamera,
          galleryLabel: l.mediaPickGallery,
          morphAnchor: morphAnchor,
        );
        if (src != null) {
          result = await widget.vaultService.captureOrPickImage(
            entryDateKey: widget.dateKey,
            source: src,
          );
        }
      case MediaType.video:
        final src = await _pickCameraOrGallery(
          cameraLabel: l.mediaRecordVideo,
          galleryLabel: l.mediaPickGallery,
          morphAnchor: morphAnchor,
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

  Future<void> _insertNewMedia(
      MediaType type, {
        dynamic morphAnchor,
      }) async {
    final attachment = await _acquireMedia(type, morphAnchor: morphAnchor);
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
    dynamic morphAnchor,
  }) async {
    _hideKeyboard();
    final p = context.palette;

    final selected = await _showFittedMorphSheet<ImageSource>(
      morphAnchor: morphAnchor,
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
    final clean = raw.trim().replaceAll('#', '');
    if (clean.isEmpty || _tags.contains(clean)) return;
    setState(() => _tags.add(clean));
    _tagController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final showEditingChrome = _isEditing && !_loading;
    final listTopPadding = topInset + (showEditingChrome ? 120 : 66);
    final listBottomPadding = bottomInset + (showEditingChrome ? 86 : 32);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _isEditing && !_isDeleted) _saveCurrentEntry();
      },
      child: ThemeSwitchingArea(
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          body: Stack(
            fit: StackFit.expand,
            children: [
              AmbientGlassBackdrop(
                mood: _selectedMood,
                moodAccent: _selectedMood?.color,
                touchOrigin: _moodTapOrigin,
                isFocusMode: _isFocusMode,
              ),

              // Full-bleed scroll area gliding smoothly behind the floating top
              // header, formatting bar, and bottom media dock for live refraction.
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    listTopPadding,
                    16,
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
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildMoodStrip(context, p),
                          const SizedBox(height: 12),
                          _buildTagsSection(context, p, l),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                    if (_isEditing)
                      DiaryRichEditor(
                        titleController: _titleController,
                        quillController: _quillController,
                        editorFocusNode: _editorFocusNode,
                        repository: widget.repository,
                        vaultService: widget.vaultService,
                        onReplaceMedia: (type) => _acquireMedia(type),
                      )
                    else
                      _buildReaderCard(p, l),
                  ],
                ),

              // Progressive edge veils behind top and bottom floating chrome.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LiquidScrollEdgeFade(
                  isTop: true,
                  height: topInset + (showEditingChrome ? 116 : 68),
                  moodAccent: _selectedMood?.color,
                ),
              ),
              if (showEditingChrome)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: LiquidScrollEdgeFade(
                    isTop: false,
                    height: bottomInset + 78,
                    moodAccent: _selectedMood?.color,
                  ),
                ),

              // Floating top header + formatting toolbar inside a unified backdrop group.
              Positioned(
                top: topInset + 10,
                left: 0,
                right: 0,
                child: GlassBackdropGroup(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildFixedHeader(context, p, l),
                      if (showEditingChrome)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                          child: LiquidGlassSurface(
                            borderRadius: 20,
                            quality: GlassQuality.premium,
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

              // Floating bottom media dock riding right above the keyboard or home bar.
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
    );
  }

  Widget _buildFixedHeader(BuildContext context, DiaryPalette p, dynamic l) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LiquidGlassScope(
        quality: GlassQuality.premium,
        useBackdropGroup: false,
        child: Row(
          children: [
            // Show the Back button only in reading mode.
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
              GlassMorphTrigger(
                builder: (ctx, anchor) => LiquidGlassIconButton(
                  size: 40,
                  iconSize: 19,
                  tooltip: l.deleteDayTooltip,
                  icon: Icons.delete_outline_rounded,
                  iconColor: p.danger,
                  onTap: () => _confirmAndDeleteDay(morphAnchor: anchor),
                ),
              ),
              const SizedBox(width: 6),
            ],
            LiquidGlassIconButton(
              size: 40,
              iconSize: 19,
              tooltip:
              _isFocusMode ? l.exitFocusModeTooltip : l.focusModeTooltip,
              icon: _isFocusMode
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              iconColor: _isFocusMode ? p.accent : p.ink,
              tint: _isFocusMode ? p.accent : null,
              onTap: _toggleFocusMode,
            ),
            // Show the Save/Done capsule only in editing mode.
            if (_isEditing) ...[
              const SizedBox(width: 6),
              LiquidGlassSurface(
                borderRadius: 22,
                variant: GlassVariant.clear,
                tintOverride: p.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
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
      ),
    );
  }

  Widget _buildMoodStrip(BuildContext context, DiaryPalette p) {
    return SizedBox(
      height: 46,
      child: GlassBackdropGroup(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          itemCount: DiaryMood.values.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, idx) {
            final mood = DiaryMood.values[idx];
            final active = _selectedMood == mood;
            return Builder(
              builder: (chipCtx) => LiquidGlassSurface(
                borderRadius: 18,
                quality: active ? GlassQuality.premium : GlassQuality.standard,
                variant: active ? GlassVariant.clear : GlassVariant.regular,
                tintOverride: active ? mood.color : null,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                stretchOnTouch: true,
                inflateOnTouch: true,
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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final tag in _tags)
          LiquidGlassSurface.hero(
            borderRadius: 15,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            stretchOnTouch: !_isEditing,
            onTap: _isEditing
                ? null
                : () {
              widget.onTagSelected?.call(tag);
              Navigator.of(context).pop(true);
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '#$tag',
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_isEditing) ...[
                  const SizedBox(width: 5),
                  GestureDetector(
                    onTap: () => setState(() => _tags.remove(tag)),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: p.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (_isEditing)
          LiquidGlassSurface.hero(
            borderRadius: 15,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 124,
              child: TextField(
                controller: _tagController,
                onSubmitted: _addTag,
                style: TextStyle(color: p.ink, fontSize: 13),
                decoration: InputDecoration(
                  hintText: l.addTagHint,
                  hintStyle: TextStyle(color: p.inkMuted, fontSize: 12.5),
                  isDense: true,
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReaderCard(DiaryPalette p, dynamic l) {
    final hasContent = _titleController.text.trim().isNotEmpty ||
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
      child: GlassBackdropGroup(
        child: LiquidGlassPillGroup(
          variant: GlassVariant.regular,
          quality: GlassQuality.premium,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassMorphTrigger(
                builder: (_, anchor) => _DockGlassButton(
                  icon: Icons.photo_camera_rounded,
                  label: l.mediaInsertImage,
                  onTap: () => _insertNewMedia(
                    MediaType.image,
                    morphAnchor: anchor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GlassMorphTrigger(
                builder: (_, anchor) => _DockGlassButton(
                  icon: Icons.videocam_rounded,
                  label: l.mediaInsertVideo,
                  onTap: () => _insertNewMedia(
                    MediaType.video,
                    morphAnchor: anchor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GlassMorphTrigger(
                builder: (_, anchor) => _DockGlassButton(
                  icon: Icons.mic_rounded,
                  label: l.mediaInsertAudio,
                  tint: p.accent,
                  onTap: () => _insertNewMedia(
                    MediaType.audio,
                    morphAnchor: anchor,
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