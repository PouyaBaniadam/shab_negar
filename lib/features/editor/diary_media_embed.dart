import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/thanos_snap_deletable.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/l10n_extension.dart';
import '../media/media_dialogs.dart';
import 'diary_document_codec.dart';

typedef MediaReplaceHandler = Future<MediaAttachment?> Function(MediaType type);

class DiaryDividerEmbedBuilder extends quill.EmbedBuilder {
  final DiaryPalette palette;

  DiaryDividerEmbedBuilder({required this.palette});

  @override
  String get key => DiaryDocumentCodec.dividerEmbedKey;

  @override
  Widget build(BuildContext context, quill.EmbedContext embedContext) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Divider(color: palette.divider, thickness: 1.2),
    );
  }
}

/// Renders local Audio, Video, and Image attachments directly inside the Quill
/// rich-text canvas with reliable Play/Preview, Replace, and Thanos-Snap Delete.
class DiaryMediaEmbedBuilder extends quill.EmbedBuilder {
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final FocusNode? editorFocusNode;
  final MediaReplaceHandler? onReplaceMedia;

  DiaryMediaEmbedBuilder({
    required this.repository,
    required this.vaultService,
    this.editorFocusNode,
    this.onReplaceMedia,
  });

  @override
  String get key => DiaryDocumentCodec.mediaEmbedKey;

  @override
  Widget build(BuildContext context, quill.EmbedContext embedContext) {
    final controller = embedContext.controller;
    final node = embedContext.node;
    final readOnly = embedContext.readOnly;
    final meta = DiaryDocumentCodec.decodeMediaPayload(node.value.data);

    bool matchesThisMedia(dynamic payload) =>
        DiaryDocumentCodec.decodeMediaPayload(payload).id == meta.id;

    return _EmbeddedMediaCard(
      key: ValueKey('embed_${meta.id}'),
      mediaId: meta.id,
      mediaType: meta.type,
      fallbackTitle: meta.title,
      readOnly: readOnly,
      editorFocusNode: editorFocusNode,
      repository: repository,
      vaultService: vaultService,
      onDelete: () {
        DiaryDocumentCodec.removeCustomEmbed(
          controller,
          embedKey: DiaryDocumentCodec.mediaEmbedKey,
          matches: matchesThisMedia,
        );
      },
      onReplace: onReplaceMedia == null
          ? null
          : () async {
              final replacement = await onReplaceMedia!(meta.type);
              if (replacement == null) return;
              final newPayload = DiaryDocumentCodec.encodeMediaPayload(
                id: replacement.id,
                type: replacement.type,
                title: replacement.title,
              );
              DiaryDocumentCodec.replaceCustomEmbed(
                controller,
                embedKey: DiaryDocumentCodec.mediaEmbedKey,
                matches: matchesThisMedia,
                newPayload: newPayload,
              );
            },
    );
  }
}

class _EmbeddedMediaCard extends StatefulWidget {
  final String mediaId;
  final MediaType mediaType;
  final String fallbackTitle;
  final bool readOnly;
  final FocusNode? editorFocusNode;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final VoidCallback onDelete;
  final Future<void> Function()? onReplace;

  const _EmbeddedMediaCard({
    super.key,
    required this.mediaId,
    required this.mediaType,
    required this.fallbackTitle,
    required this.readOnly,
    this.editorFocusNode,
    required this.repository,
    required this.vaultService,
    required this.onDelete,
    this.onReplace,
  });

  @override
  State<_EmbeddedMediaCard> createState() => _EmbeddedMediaCardState();
}

class _EmbeddedMediaCardState extends State<_EmbeddedMediaCard> {
  final ThanosSnapController _snapCtrl = ThanosSnapController();
  late final Future<({MediaAttachment? meta, File? file})> _loadFuture;
  bool _holdingFocusForModal = false;

  @override
  void initState() {
    super.initState();
    _loadFuture = _resolve();
  }

  @override
  void dispose() {
    // Never leave the parent QuillEditor FocusNode permanently locked if this
    // embed is unmounted after deletion or widget rebuild.
    if (!_holdingFocusForModal) {
      _restoreFocusNode(widget.editorFocusNode);
    }
    super.dispose();
  }

  Future<({MediaAttachment? meta, File? file})> _resolve() async {
    final meta = await widget.repository.getMediaById(widget.mediaId);
    if (meta == null) return (meta: null, file: null);
    final file = await widget.vaultService.resolveFile(meta.relativePath);
    if (!await file.exists()) return (meta: meta, file: null);
    return (meta: meta, file: file);
  }

  static void _restoreFocusNode(FocusNode? node) {
    if (node == null) return;
    try {
      if (node.context != null) {
        node.canRequestFocus = true;
      }
    } catch (_) {}
  }

  /// Temporarily blocks `QuillEditor` from requesting IME keyboard focus when
  /// touching an embedded media card so the keyboard does not flash open.
  void _blockEditorKeyboardOnTouch() {
    final node = widget.editorFocusNode;
    if (node != null) {
      node.canRequestFocus = false;
      node.unfocus();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
  }

  /// Restores focus capability on the parent `FocusNode` directly without
  /// relying on this card's `mounted` state (which becomes false after deletion).
  void _scheduleFocusRestore([int delayMs = 200]) {
    final node = widget.editorFocusNode;
    if (node == null) return;
    Future<void>.delayed(Duration(milliseconds: delayMs), () {
      if (!_holdingFocusForModal) {
        _restoreFocusNode(node);
      }
    });
  }

  Future<void> _openPreview(
      BuildContext context, File file, String title) async {
    _holdingFocusForModal = true;
    _blockEditorKeyboardOnTouch();
    try {
      switch (widget.mediaType) {
        case MediaType.audio:
          await MediaDialogs.showAudio(context, file: file, title: title);
        case MediaType.video:
          await MediaDialogs.showVideo(context, file: file, title: title);
        case MediaType.image:
          await MediaDialogs.showImage(context, file: file, title: title);
      }
    } finally {
      _holdingFocusForModal = false;
      _blockEditorKeyboardOnTouch();
      _scheduleFocusRestore(220);
    }
  }

  Future<void> _handleReplace() async {
    if (widget.onReplace == null) return;
    _holdingFocusForModal = true;
    _blockEditorKeyboardOnTouch();
    try {
      await widget.onReplace!();
    } finally {
      _holdingFocusForModal = false;
      _blockEditorKeyboardOnTouch();
      _scheduleFocusRestore(220);
    }
  }

  void _handleDeleteTap() {
    _holdingFocusForModal = false;
    _blockEditorKeyboardOnTouch();
    _scheduleFocusRestore(160);
    _snapCtrl.snap();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return FutureBuilder(
      future: _loadFuture,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final file = data?.file;
        final title = (data?.meta?.title.isNotEmpty ?? false)
            ? data!.meta!.title
            : widget.fallbackTitle;

        final (icon, actionLabel) = switch (widget.mediaType) {
          MediaType.audio => (Icons.graphic_eq_rounded, l.mediaPlayAudio),
          MediaType.video => (Icons.play_circle_fill_rounded, l.mediaPlayVideo),
          MediaType.image => (Icons.image_rounded, l.mediaViewImage),
        };

        return ThanosSnapDeletable(
          controller: _snapCtrl,
          onCompleted: () {
            widget.onDelete();
            _restoreFocusNode(widget.editorFocusNode);
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => _blockEditorKeyboardOnTouch(),
            onPointerUp: (_) {
              if (!_holdingFocusForModal) _scheduleFocusRestore(160);
            },
            onPointerCancel: (_) {
              if (!_holdingFocusForModal) _scheduleFocusRestore(160);
            },
            child: LiquidGlassSurface(
              isNested: true,
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.all(10),
              borderRadius: 20,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: file == null
                          ? null
                          : () => _openPreview(context, file, title),
                      child: Row(
                        children: [
                          if (widget.mediaType == MediaType.image &&
                              file != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                file,
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                                cacheWidth: 162,
                              ),
                            )
                          else
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: p.accent.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(icon, color: p.accent, size: 24),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  file == null &&
                                          snapshot.connectionState ==
                                              ConnectionState.done
                                      ? l.mediaMissingFile
                                      : actionLabel,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (title.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.inkMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!widget.readOnly) ...[
                    if (widget.onReplace != null)
                      IconButton(
                        tooltip: l.replace,
                        visualDensity: VisualDensity.compact,
                        onPressed: _handleReplace,
                        icon: Icon(
                          Icons.swap_horiz_rounded,
                          size: 19,
                          color: p.accent,
                        ),
                      ),
                    IconButton(
                      tooltip: l.delete,
                      visualDensity: VisualDensity.compact,
                      onPressed: _handleDeleteTap,
                      icon: Icon(
                        CupertinoIcons.trash,
                        size: 19,
                        color: p.danger,
                      ),
                    ),
                  ] else
                    GestureDetector(
                      onTap: file == null
                          ? null
                          : () => _openPreview(context, file, title),
                      child: Icon(
                        Icons.open_in_full_rounded,
                        size: 17,
                        color: p.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
