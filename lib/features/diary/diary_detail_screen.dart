import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/theme/glass_theme.dart';
import '../../core/utils/jalali_calendar_helper.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../core/widgets/liquid_glass_surface.dart';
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

  Future<void> _confirmAndDeleteDay() async {
    _hideKeyboard();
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

  Future<void> _selectMood(DiaryMood mood) async {
    setState(() {
      _selectedMood = _selectedMood == mood ? null : mood;
    });
    if (!_isEditing) {
      await _saveCurrentEntry();
    }
  }

  Future<MediaAttachment?> _acquireMedia(MediaType type) async {
    _hideKeyboard();
    final l = context.l10n;
    MediaAttachment? result;

    switch (type) {
      case MediaType.audio:
        result = await SiriVoiceRecorderSheet.show(
          context,
          entryDateKey: widget.dateKey,
          vaultService: widget.vaultService,
        );
      case MediaType.image:
        final src = await _pickCameraOrGallery(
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
        final src = await _pickCameraOrGallery(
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
    final selected = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: LiquidGlassSurface(
          borderRadius: 26,
          useBackdropGroup: false,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: Text(cameraLabel),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(galleryLabel),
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
              AmbientGlassBackdrop(moodAccent: _selectedMood?.color),
              SafeArea(
                child: Column(
                  children: [
                    _buildFixedHeader(context, p, l),
                    if (_isEditing && !_loading)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                        child: LiquidGlassSurface(
                          borderRadius: 18,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: DiaryEditorToolbar(
                            controller: _quillController,
                            focusNode: _editorFocusNode,
                            onInsertDivider: () =>
                                DiaryRichEditor.insertDivider(_quillController),
                          ),
                        ),
                      ),
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                              children: [
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 260),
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
                                  DiaryRichEditor(
                                    titleController: _titleController,
                                    quillController: _quillController,
                                    editorFocusNode: _editorFocusNode,
                                    repository: widget.repository,
                                    vaultService: widget.vaultService,
                                    onReplaceMedia: _acquireMedia,
                                  )
                                else
                                  _buildReaderCard(p, l),
                              ],
                            ),
                    ),
                    if (_isEditing && !_loading)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: _buildBottomMediaDock(p, l),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFixedHeader(BuildContext context, DiaryPalette p, dynamic l) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: LiquidGlassScope(
        child: Row(
          children: [
            LiquidGlassIconButton(
              size: 38,
              iconSize: 19,
              icon: Icons.arrow_back_rounded,
              iconColor: p.ink,
              onTap: () async {
                if (_isEditing && !_isDeleted) await _saveCurrentEntry();
                if (context.mounted) Navigator.of(context).pop(true);
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LiquidGlassSurface(
                borderRadius: 20,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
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
              LiquidGlassIconButton(
                size: 38,
                iconSize: 19,
                tooltip: l.deleteDayTooltip,
                icon: Icons.delete_outline_rounded,
                iconColor: p.danger,
                onTap: _confirmAndDeleteDay,
              ),
              const SizedBox(width: 6),
            ],
            LiquidGlassIconButton(
              size: 38,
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
            if (_isEditing) ...[
              const SizedBox(width: 6),
              LiquidGlassSurface(
                borderRadius: 20,
                tintOverride: p.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                stretchOnTouch: true,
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
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        itemCount: DiaryMood.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final mood = DiaryMood.values[idx];
          final active = _selectedMood == mood;
          return LiquidGlassSurface(
            borderRadius: 16,
            tintOverride: active ? mood.color : null,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            stretchOnTouch: true,
            onTap: () => _selectMood(mood),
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
          );
        },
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
          LiquidGlassSurface(
            borderRadius: 14,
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
          LiquidGlassSurface(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 120,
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

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _enterEditMode(),
      child: LiquidGlassSurface(
        borderRadius: 26,
        padding: const EdgeInsets.all(20),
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
      ),
    );
  }

  Widget _buildBottomMediaDock(DiaryPalette p, dynamic l) {
    return Center(
      child: LiquidGlassPillGroup(
        variant: GlassVariant.regular,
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
