import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
import '../../core/widgets/thanos_snap_deletable.dart';
import '../../l10n/l10n_extension.dart';
import '../markdown/diary_media_syntax.dart';
import 'diary_document_codec.dart';

/// Renders a crisp, interactive GitHub Alert callout card inside QuillEditor.
class DiaryAlertEmbedBuilder extends quill.EmbedBuilder {
  @override
  String get key => DiaryDocumentCodec.alertEmbedKey;

  @override
  Widget build(BuildContext context, quill.EmbedContext embedContext) {
    final controller = embedContext.controller;
    final node = embedContext.node;
    final readOnly = embedContext.readOnly;
    final rawPayload = node.value.data;
    final meta = DiaryDocumentCodec.decodeAlertPayload(rawPayload);
    final style = DiaryAlertStyle.of(context, meta.type);

    bool matchesThisAlert(dynamic payload) => payload == rawPayload;

    return _SnappableAlertEmbed(
      meta: meta,
      style: style,
      readOnly: readOnly,
      onDelete: () {
        DiaryDocumentCodec.removeCustomEmbed(
          controller,
          embedKey: DiaryDocumentCodec.alertEmbedKey,
          matches: matchesThisAlert,
        );
      },
      onEdit: () async {
        FocusManager.instance.primaryFocus?.unfocus();
        SystemChannels.textInput.invokeMethod('TextInput.hide');
        final updated = await DiaryAlertDialog.show(
          context,
          initialType: meta.type,
          initialBody: meta.body,
          isEditing: true,
        );
        if (updated == null) return;
        final newPayload = DiaryDocumentCodec.encodeAlertPayload(
          type: updated.type,
          body: updated.body,
        );
        DiaryDocumentCodec.replaceCustomEmbed(
          controller,
          embedKey: DiaryDocumentCodec.alertEmbedKey,
          matches: matchesThisAlert,
          newPayload: newPayload,
        );
      },
    );
  }
}

class _SnappableAlertEmbed extends StatelessWidget {
  final ({String type, String body}) meta;
  final DiaryAlertStyle style;
  final bool readOnly;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  _SnappableAlertEmbed({
    required this.meta,
    required this.style,
    required this.readOnly,
    required this.onDelete,
    required this.onEdit,
  }) : _snapCtrl = ThanosSnapController();

  final ThanosSnapController _snapCtrl;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return ThanosSnapDeletable(
      controller: _snapCtrl,
      onCompleted: onDelete,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: style.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: style.border, width: 1.0),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: style.accent),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: readOnly ? null : onEdit,
                                    child: Row(
                                      children: [
                                        Icon(
                                          style.icon,
                                          size: 17,
                                          color: style.accent,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            style.label,
                                            style: TextStyle(
                                              color: style.accent,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (!readOnly)
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 16,
                                            color: style.accent
                                                .withValues(alpha: 0.75),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (!readOnly) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    tooltip: l.delete,
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    onPressed: () => _snapCtrl.snap(),
                                    icon: Icon(
                                      CupertinoIcons.trash,
                                      size: 18,
                                      color: p.danger,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (meta.body.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: readOnly ? null : onEdit,
                                child: Text(
                                  meta.body,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 14,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fitted sheet body used directly inside `GlassModalSheet.show(morphFrom:)`.
class DiaryAlertSheetBody extends StatelessWidget {
  final String initialType;
  final String initialBody;
  final bool isEditing;

  const DiaryAlertSheetBody({
    super.key,
    this.initialType = 'NOTE',
    this.initialBody = '',
    this.isEditing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: _DiaryAlertEditorForm(
            initialType: initialType,
            initialBody: initialBody,
            isEditing: isEditing,
          ),
        ),
      ),
    );
  }
}

/// Modal dialog for inserting or editing a GitHub Alert callout card when
/// triggered from inside the document canvas.
class DiaryAlertDialog extends StatelessWidget {
  final String initialType;
  final String initialBody;
  final bool isEditing;

  const DiaryAlertDialog({
    super.key,
    this.initialType = 'NOTE',
    this.initialBody = '',
    this.isEditing = false,
  });

  static Future<({String type, String body})?> show(
    BuildContext context, {
    String initialType = 'NOTE',
    String initialBody = '',
    bool isEditing = false,
  }) {
    return showLiquidGlassDialog<({String type, String body})>(
      context: context,
      builder: (_) => DiaryAlertDialog(
        initialType: initialType,
        initialBody: initialBody,
        isEditing: isEditing,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: LiquidGlassSurface(
        borderRadius: 26,
        useBackdropGroup: false,
        padding: const EdgeInsets.all(18),
        child: _DiaryAlertEditorForm(
          initialType: initialType,
          initialBody: initialBody,
          isEditing: isEditing,
        ),
      ),
    );
  }
}

class _DiaryAlertEditorForm extends StatefulWidget {
  final String initialType;
  final String initialBody;
  final bool isEditing;

  const _DiaryAlertEditorForm({
    required this.initialType,
    required this.initialBody,
    required this.isEditing,
  });

  @override
  State<_DiaryAlertEditorForm> createState() => _DiaryAlertEditorFormState();
}

class _DiaryAlertEditorFormState extends State<_DiaryAlertEditorForm> {
  late String _selectedType;
  late final TextEditingController _bodyController;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _bodyController = TextEditingController(text: widget.initialBody);
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final activeStyle = DiaryAlertStyle.of(context, _selectedType);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(activeStyle.icon, color: activeStyle.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.isEditing ? l.alertEditTitle : l.alertDialogTitle,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.inkMuted, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in DiaryAlertStyle.allTypes)
                Builder(
                  builder: (ctx) {
                    final st = DiaryAlertStyle.of(ctx, type);
                    final selected = _selectedType == type;
                    return LiquidSpringInteraction(
                      onTap: () => setState(() => _selectedType = type),
                      borderRadius: BorderRadius.circular(12),
                      inflateOnPress: true,
                      scaleDelta: 0.06,
                      maxDragOffset: 2.5,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? st.accent.withValues(
                                  alpha: p.isLight ? 0.18 : 0.28,
                                )
                              : st.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? st.accent : st.border,
                            width: selected ? 1.8 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(st.icon, size: 16, color: st.accent),
                            const SizedBox(width: 6),
                            Text(
                              st.label,
                              style: TextStyle(
                                color: st.accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _bodyController,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            style: TextStyle(color: p.ink, fontSize: 14, height: 1.6),
            decoration: InputDecoration(
              hintText: l.alertBodyHint,
              hintStyle: TextStyle(color: p.inkMuted, fontSize: 13.5),
              filled: true,
              fillColor: p.isLight
                  ? Colors.black.withValues(alpha: 0.04)
                  : Colors.white.withValues(alpha: 0.06),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: activeStyle.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: activeStyle.accent,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: activeStyle.accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(
                  (type: _selectedType, body: _bodyController.text.trim()),
                ),
                child: Text(l.linkApply),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
