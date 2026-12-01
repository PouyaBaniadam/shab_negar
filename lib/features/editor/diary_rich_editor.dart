import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/quill_delta.dart' as quill_delta;
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/l10n_extension.dart';
import 'diary_alert_embed.dart';
import 'diary_document_codec.dart';
import 'diary_editor_styles.dart';
import 'diary_media_embed.dart';

/// Reusable WYSIWYG rich-text editor canvas with live inline media embeds
/// and keyboard-Enter block-format preservation for Android/iOS IMEs.
class DiaryRichEditor extends StatefulWidget {
  final TextEditingController titleController;
  final quill.QuillController quillController;
  final FocusNode editorFocusNode;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final MediaReplaceHandler onReplaceMedia;

  const DiaryRichEditor({
    super.key,
    required this.titleController,
    required this.quillController,
    required this.editorFocusNode,
    required this.repository,
    required this.vaultService,
    required this.onReplaceMedia,
  });

  /// Inserts a visual inline media card at the current cursor position.
  static void insertMediaEmbed(
    quill.QuillController controller,
    MediaAttachment attachment,
  ) {
    final sel = controller.selection;
    final docLen = controller.document.length;
    final safeIndex = sel.isValid && sel.baseOffset >= 0
        ? sel.baseOffset.clamp(0, (docLen - 1).clamp(0, docLen))
        : (docLen - 1).clamp(0, docLen);
    final length = sel.isValid && sel.extentOffset > sel.baseOffset
        ? sel.extentOffset - sel.baseOffset
        : 0;

    final payload = DiaryDocumentCodec.encodeMediaPayload(
      id: attachment.id,
      type: attachment.type,
      title: attachment.title,
    );

    controller.replaceText(
      safeIndex,
      length,
      quill.BlockEmbed.custom(
        quill.CustomBlockEmbed(DiaryDocumentCodec.mediaEmbedKey, payload),
      ),
      null,
    );
    controller.replaceText(safeIndex + 1, 0, '\n', null);
    controller.updateSelection(
      TextSelection.collapsed(offset: safeIndex + 2),
      quill.ChangeSource.local,
    );
  }

  /// Inserts a horizontal divider at the current cursor position.
  static void insertDivider(quill.QuillController controller) {
    final sel = controller.selection;
    final docLen = controller.document.length;
    final safeIndex = sel.isValid && sel.baseOffset >= 0
        ? sel.baseOffset.clamp(0, (docLen - 1).clamp(0, docLen))
        : (docLen - 1).clamp(0, docLen);
    final length = sel.isValid && sel.extentOffset > sel.baseOffset
        ? sel.extentOffset - sel.baseOffset
        : 0;

    controller.replaceText(
      safeIndex,
      length,
      quill.BlockEmbed.custom(
        const quill.CustomBlockEmbed(DiaryDocumentCodec.dividerEmbedKey, 'hr'),
      ),
      null,
    );
    controller.replaceText(safeIndex + 1, 0, '\n', null);
    controller.updateSelection(
      TextSelection.collapsed(offset: safeIndex + 2),
      quill.ChangeSource.local,
    );
  }

  static void insertAlertEmbed(
    quill.QuillController controller, {
    required String type,
    required String body,
  }) {
    final sel = controller.selection;
    final docLen = controller.document.length;
    final safeIndex = sel.isValid && sel.baseOffset >= 0
        ? sel.baseOffset.clamp(0, (docLen - 1).clamp(0, docLen))
        : (docLen - 1).clamp(0, docLen);
    final length = sel.isValid && sel.extentOffset > sel.baseOffset
        ? sel.extentOffset - sel.baseOffset
        : 0;

    final payload = DiaryDocumentCodec.encodeAlertPayload(
      type: type,
      body: body,
    );

    controller.replaceText(
      safeIndex,
      length,
      quill.BlockEmbed.custom(
        quill.CustomBlockEmbed(DiaryDocumentCodec.alertEmbedKey, payload),
      ),
      null,
    );
    controller.replaceText(safeIndex + 1, 0, '\n', null);
    controller.updateSelection(
      TextSelection.collapsed(offset: safeIndex + 2),
      quill.ChangeSource.local,
    );
  }

  @override
  State<DiaryRichEditor> createState() => _DiaryRichEditorState();
}

class _DiaryRichEditorState extends State<DiaryRichEditor> {
  final ScrollController _editorScrollController = ScrollController();
  StreamSubscription<quill.DocChange>? _docChangeSub;
  bool _isPreservingBlockFormat = false;

  static const Set<String> _blockAttrKeys = {
    'header',
    'blockquote',
    'code-block',
    'list',
    'direction',
    'align',
  };

  @override
  void initState() {
    super.initState();
    _subscribeDocChanges();
  }

  @override
  void didUpdateWidget(covariant DiaryRichEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quillController != widget.quillController) {
      _docChangeSub?.cancel();
      _subscribeDocChanges();
    }
  }

  @override
  void dispose() {
    _docChangeSub?.cancel();
    _editorScrollController.dispose();
    super.dispose();
  }

  void _subscribeDocChanges() {
    _docChangeSub =
        widget.quillController.document.changes.listen(_handleDocChange);
  }

  /// Preserves previous-line block attributes (such as H1/H2/H3) when the
  /// mobile keyboard inserts a raw newline before the formatted line terminator.
  void _handleDocChange(quill.DocChange docChange) {
    if (_isPreservingBlockFormat ||
        docChange.source != quill.ChangeSource.local) {
      return;
    }

    int beforePos = 0;
    int afterPos = 0;
    int newlineCount = 0;
    int? insertedNewlineOffset;
    int? beforeLookupOffset;

    for (final op in docChange.change.toList()) {
      if (op.isRetain) {
        final len = op.length ?? 0;
        beforePos += len;
        afterPos += len;
      } else if (op.isDelete) {
        beforePos += op.length ?? 0;
      } else if (op.isInsert) {
        final data = op.data;
        if (data is String) {
          final matches = '\n'.allMatches(data).toList();
          if (matches.isNotEmpty) {
            newlineCount += matches.length;
            insertedNewlineOffset = afterPos + matches.last.start;
            beforeLookupOffset = beforePos;
          }
          afterPos += data.length;
        } else {
          afterPos += 1;
        }
      }
    }

    // Only intercept single keyboard Enter presses, never multi-line pastes.
    if (newlineCount != 1 ||
        insertedNewlineOffset == null ||
        beforeLookupOffset == null) {
      return;
    }

    final beforeLine = _readLineAtOffset(docChange.before, beforeLookupOffset);
    if (beforeLine == null) return;

    final previousBlockAttrs = <String, dynamic>{
      for (final entry in beforeLine.attrs.entries)
        if (_blockAttrKeys.contains(entry.key) && entry.value != null)
          entry.key: entry.value,
    };
    if (previousBlockAttrs.isEmpty) return;

    final targetNewlineOffset = insertedNewlineOffset;
    scheduleMicrotask(() {
      if (!mounted) return;
      final c = widget.quillController;
      if (targetNewlineOffset >= c.document.length) return;

      final afterLine = _readLineAtOffset(
        c.document.toDelta(),
        targetNewlineOffset,
      );
      if (afterLine == null || afterLine.lineText.trim().isEmpty) return;

      final missingAttrs = <quill.Attribute<dynamic>>[];
      for (final entry in previousBlockAttrs.entries) {
        if (afterLine.attrs[entry.key] != entry.value) {
          final resolved = _resolveBlockAttribute(entry.key, entry.value);
          if (resolved != null) missingAttrs.add(resolved);
        }
      }

      // Drop newly created empty lines after headings back to normal paragraph.
      final nextLineOffset = targetNewlineOffset + 1;
      bool shouldClearNextLineHeader = false;
      if (previousBlockAttrs.containsKey('header') &&
          nextLineOffset < c.document.length) {
        final nextLine = _readLineAtOffset(
          c.document.toDelta(),
          nextLineOffset,
        );
        if (nextLine != null &&
            nextLine.lineText.trim().isEmpty &&
            nextLine.attrs.containsKey('header')) {
          shouldClearNextLineHeader = true;
        }
      }

      if (missingAttrs.isEmpty && !shouldClearNextLineHeader) return;

      _isPreservingBlockFormat = true;
      try {
        final savedSelection = c.selection;
        for (final attr in missingAttrs) {
          c.formatText(targetNewlineOffset, 1, attr);
        }
        if (shouldClearNextLineHeader && nextLineOffset < c.document.length) {
          c.formatText(
            nextLineOffset,
            1,
            quill.Attribute.clone(quill.Attribute.header, null),
          );
        }
        if (savedSelection.isValid &&
            savedSelection.extentOffset <= c.document.length) {
          c.updateSelection(savedSelection, quill.ChangeSource.local);
        }
      } finally {
        _isPreservingBlockFormat = false;
      }
    });
  }

  ({String lineText, Map<String, dynamic> attrs})? _readLineAtOffset(
    quill_delta.Delta delta,
    int targetOffset,
  ) {
    int pos = 0;
    final lineBuffer = StringBuffer();

    for (final op in delta.toList()) {
      if (!op.isInsert) continue;
      final data = op.data;
      if (data is String) {
        int start = 0;
        while (true) {
          final nl = data.indexOf('\n', start);
          if (nl == -1) {
            lineBuffer.write(data.substring(start));
            pos += data.length - start;
            break;
          }
          final segLen = nl - start;
          lineBuffer.write(data.substring(start, nl));
          final nlPos = pos + segLen;
          if (targetOffset <= nlPos) {
            return (
              lineText: lineBuffer.toString(),
              attrs: Map<String, dynamic>.from(op.attributes ?? const {}),
            );
          }
          lineBuffer.clear();
          pos = nlPos + 1;
          start = nl + 1;
        }
      } else {
        pos += 1;
      }
    }
    return null;
  }

  quill.Attribute<dynamic>? _resolveBlockAttribute(String key, dynamic value) {
    switch (key) {
      case 'header':
        final level = value is int ? value : int.tryParse(value.toString());
        if (level != null && level >= 1 && level <= 3) {
          return quill.HeaderAttribute(level: level);
        }
        return null;
      case 'blockquote':
        return quill.Attribute.blockQuote;
      case 'code-block':
        return quill.Attribute.codeBlock;
      case 'list':
        return switch (value.toString()) {
          'bullet' => quill.Attribute.ul,
          'ordered' => quill.Attribute.ol,
          'checked' => quill.Attribute.checked,
          'unchecked' => quill.Attribute.unchecked,
          _ => null,
        };
      case 'direction':
        return value == 'rtl' ? quill.Attribute.rtl : null;
      case 'align':
        return value is String
            ? quill.Attribute<String>(
                'align', quill.AttributeScope.block, value)
            : null;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return LiquidGlassSurface(
      borderRadius: 26,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: widget.titleController,
            style: TextStyle(
              color: p.ink,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              hintText: l.entryTitleHint,
              hintStyle: TextStyle(color: p.inkMuted),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(color: p.divider, height: 1),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 280),
            child: quill.QuillEditor.basic(
              controller: widget.quillController,
              focusNode: widget.editorFocusNode,
              scrollController: _editorScrollController,
              config: quill.QuillEditorConfig(
                placeholder: l.entryBodyHint,
                scrollable: false,
                autoFocus: false,
                padding: const EdgeInsets.symmetric(vertical: 6),
                customStyles: DiaryEditorStyles.build(p),
                embedBuilders: [
                  DiaryMediaEmbedBuilder(
                    repository: widget.repository,
                    vaultService: widget.vaultService,
                    onReplaceMedia: widget.onReplaceMedia,
                  ),
                  DiaryAlertEmbedBuilder(),
                  DiaryDividerEmbedBuilder(palette: p),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
