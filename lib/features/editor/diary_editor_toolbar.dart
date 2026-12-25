import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/diary_silky_scroll.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
import '../../l10n/l10n_extension.dart';
import '../markdown/diary_media_syntax.dart';
import 'diary_alert_embed.dart';
import 'diary_document_codec.dart';
import 'diary_rich_editor.dart';

class DiaryEditorToolbar extends StatefulWidget {
  final quill.QuillController controller;
  final FocusNode focusNode;
  final VoidCallback onInsertDivider;

  const DiaryEditorToolbar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onInsertDivider,
  });

  @override
  State<DiaryEditorToolbar> createState() => _DiaryEditorToolbarState();
}

class _DiaryEditorToolbarState extends State<DiaryEditorToolbar> {
  static const List<String> _paletteHexColors = [
    '#EF4444',
    '#F97316',
    '#F59E0B',
    '#10B981',
    '#06B6D4',
    '#3B82F6',
    '#6366F1',
    '#A855F7',
    '#EC4899',
    '#94A3B8',
  ];

  String _lastStyleSignature = '';

  String _styleSignature() {
    final c = widget.controller;
    final attrs = c.getSelectionStyle().attributes;
    return [
      c.hasUndo,
      c.hasRedo,
      attrs.containsKey('bold'),
      attrs.containsKey('italic'),
      attrs.containsKey('underline'),
      attrs.containsKey('strike'),
      attrs.containsKey('blockquote'),
      attrs.containsKey('link'),
      attrs['header']?.value,
      attrs['list']?.value,
      attrs['align']?.value,
      attrs['color']?.value,
    ].join('|');
  }

  @override
  void initState() {
    super.initState();
    _lastStyleSignature = _styleSignature();
    widget.controller.addListener(_onSelectionChanged);
  }

  @override
  void didUpdateWidget(covariant DiaryEditorToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onSelectionChanged);
      _lastStyleSignature = _styleSignature();
      widget.controller.addListener(_onSelectionChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSelectionChanged);
    super.dispose();
  }

  void _onSelectionChanged() {
    if (!mounted) return;
    final next = _styleSignature();
    if (next == _lastStyleSignature) return;
    _lastStyleSignature = next;
    setState(() {});
  }

  void _ensureValidSelection() {
    final c = widget.controller;
    if (!c.selection.isValid || c.selection.baseOffset < 0) {
      final docLen = c.document.length;
      final safe = (docLen - 1).clamp(0, docLen);
      c.updateSelection(
        TextSelection.collapsed(offset: safe),
        quill.ChangeSource.local,
      );
    }
  }

  void _restoreFocus() {
    widget.focusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.focusNode.hasFocus) {
        widget.focusNode.requestFocus();
      }
    });
  }

  void _toggle(quill.Attribute<dynamic> attribute) {
    _ensureValidSelection();
    final c = widget.controller;
    final current = c.getSelectionStyle().attributes[attribute.key];
    if (current != null && current.value == attribute.value) {
      c.formatSelection(quill.Attribute.clone(attribute, null));
    } else {
      c.formatSelection(attribute);
    }
    _restoreFocus();
  }

  void _togglePhysicalAlign(String physicalAlign) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final attr = DiaryAlignmentHelper.quillAttributeForPhysical(
      physicalAlign,
      isRtl: isRtl,
    );
    _toggle(attr);
  }

  void _toggleHeader(int level) {
    _ensureValidSelection();
    final c = widget.controller;
    final current = c.getSelectionStyle().attributes['header']?.value;
    final isCurrent =
        current == level ||
        (current is String && int.tryParse(current) == level);
    if (isCurrent) {
      c.formatSelection(quill.Attribute.clone(quill.Attribute.header, null));
    } else {
      c.formatSelection(quill.HeaderAttribute(level: level));
    }
    _restoreFocus();
  }

  Future<void> _openColorPickerSheet(
    String? currentHex,
    dynamic morphAnchor,
  ) async {
    _ensureValidSelection();
    final selected =
        await showLiquidGlassModalSheet<({String? hex, bool reset})>(
          context: context,
          morphFrom: morphAnchor,
          detents: const {GlassSheetDetent.fitted},
          builder: (_) => _GlassColorPickerSheetBody(
            hexOptions: _paletteHexColors,
            activeHex: DiaryColorUtils.normalizeHex(currentHex),
          ),
        );

    if (selected == null || !mounted) {
      _restoreFocus();
      return;
    }

    final c = widget.controller;
    if (selected.reset || selected.hex == null) {
      c.formatSelection(quill.Attribute.clone(quill.Attribute.color, null));
    } else {
      c.formatSelection(quill.ColorAttribute(selected.hex));
    }
    _restoreFocus();
  }

  Future<void> _openGithubAlertSheet(dynamic morphAnchor) async {
    _ensureValidSelection();
    final result =
        await showLiquidGlassModalSheet<({String type, String body})>(
          context: context,
          morphFrom: morphAnchor,
          detents: const {GlassSheetDetent.fitted},
          builder: (_) => const DiaryAlertSheetBody(),
        );
    if (result == null || !mounted) return;
    DiaryRichEditor.insertAlertEmbed(
      widget.controller,
      type: result.type,
      body: result.body,
    );
  }

  Future<void> _openLinkSheet(dynamic morphAnchor) async {
    _ensureValidSelection();
    final c = widget.controller;
    final sel = c.selection;
    final hasSelection = sel.isValid && !sel.isCollapsed && sel.start < sel.end;
    final selectedText = hasSelection
        ? c.document.getPlainText(sel.start, sel.end - sel.start).trim()
        : '';
    final existingUrl =
        c.getSelectionStyle().attributes['link']?.value?.toString() ?? '';

    final result =
        await showLiquidGlassModalSheet<
          ({String text, String url, bool remove})
        >(
          context: context,
          morphFrom: morphAnchor,
          detents: const {GlassSheetDetent.fitted},
          builder: (_) => _GlassLinkSheetBody(
            initialText: selectedText,
            initialUrl: existingUrl,
          ),
        );

    if (result == null) {
      _restoreFocus();
      return;
    }

    if (result.remove) {
      c.formatSelection(quill.Attribute.clone(quill.Attribute.link, null));
      _restoreFocus();
      return;
    }

    final rawUrl = result.url.trim();
    if (rawUrl.isEmpty) {
      _restoreFocus();
      return;
    }

    final formattedUrl =
        (rawUrl.startsWith('http://') ||
            rawUrl.startsWith('https://') ||
            rawUrl.startsWith('mailto:'))
        ? rawUrl
        : 'https://$rawUrl';

    final displayText = result.text.trim();
    if (hasSelection) {
      if (displayText.isNotEmpty && displayText != selectedText) {
        c.replaceText(sel.start, sel.end - sel.start, displayText, null);
        c.formatText(
          sel.start,
          displayText.length,
          quill.LinkAttribute(formattedUrl),
        );
      } else {
        c.formatSelection(quill.LinkAttribute(formattedUrl));
      }
    } else {
      final insertText = displayText.isNotEmpty ? displayText : formattedUrl;
      final offset = sel.baseOffset;
      c.replaceText(offset, 0, insertText, null);
      c.formatText(
        offset,
        insertText.length,
        quill.LinkAttribute(formattedUrl),
      );
      c.updateSelection(
        TextSelection.collapsed(offset: offset + insertText.length),
        quill.ChangeSource.local,
      );
    }

    _restoreFocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final c = widget.controller;
    final styles = c.getSelectionStyle();
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final headerVal = styles.attributes['header']?.value;
    final headerLevel = headerVal is int
        ? headerVal
        : (int.tryParse(headerVal?.toString() ?? '') ?? 0);

    final listVal = styles.attributes['list']?.value?.toString();
    final physicalAlign = DiaryAlignmentHelper.quillValueToPhysical(
      styles.attributes['align']?.value?.toString(),
      isRtl: isRtl,
    );
    final activeColorHex = styles.attributes['color']?.value?.toString();
    final activeColor = DiaryColorUtils.parseHex(activeColorHex);

    // No vertical parent inside the floating top header, so mouse wheel,
    // Shift+wheel, trackpad, and click-and-drag all scroll horizontally smoothly.
    return DiarySilkyScroll.horizontal(
      builder: (ctx, controller, physics, _) => SingleChildScrollView(
        controller: controller,
        physics: physics,
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FormatButton(
              icon: Icons.undo_rounded,
              tooltip: l.toolbarUndo,
              enabled: c.hasUndo,
              onTap: () {
                c.undo();
                _restoreFocus();
              },
            ),
            _FormatButton(
              icon: Icons.redo_rounded,
              tooltip: l.toolbarRedo,
              enabled: c.hasRedo,
              onTap: () {
                c.redo();
                _restoreFocus();
              },
            ),
            _ToolbarSeparator(color: p.divider),
            _FormatButton(
              icon: Icons.format_bold_rounded,
              tooltip: l.toolbarBold,
              selected: styles.containsKey('bold'),
              onTap: () => _toggle(quill.Attribute.bold),
            ),
            _FormatButton(
              icon: Icons.format_italic_rounded,
              tooltip: l.toolbarItalic,
              selected: styles.containsKey('italic'),
              onTap: () => _toggle(quill.Attribute.italic),
            ),
            _FormatButton(
              icon: Icons.format_underlined_rounded,
              tooltip: l.toolbarUnderline,
              selected: styles.containsKey('underline'),
              onTap: () => _toggle(quill.Attribute.underline),
            ),
            GlassMorphTrigger(
              builder: (_, anchor) => _ColorFormatButton(
                tooltip: l.toolbarTextColor,
                activeColor: activeColor,
                onTap: () => _openColorPickerSheet(activeColorHex, anchor),
              ),
            ),
            _FormatButton(
              icon: Icons.format_strikethrough_rounded,
              tooltip: l.toolbarStrikethrough,
              selected: styles.containsKey('strike'),
              onTap: () => _toggle(quill.Attribute.strikeThrough),
            ),
            _ToolbarSeparator(color: p.divider),
            _FormatButton(
              icon: Icons.horizontal_rule_rounded,
              tooltip: l.toolbarInsertDivider,
              onTap: () {
                widget.onInsertDivider();
                _restoreFocus();
              },
            ),
            _FormatButton(
              icon: Icons.checklist_rounded,
              tooltip: l.toolbarChecklist,
              selected: listVal == 'checked' || listVal == 'unchecked',
              onTap: () => _toggle(quill.Attribute.unchecked),
            ),
            _FormatButton(
              icon: Icons.format_list_bulleted_rounded,
              tooltip: l.toolbarBulletList,
              selected: listVal == 'bullet',
              onTap: () => _toggle(quill.Attribute.ul),
            ),
            _FormatButton(
              icon: Icons.format_list_numbered_rounded,
              tooltip: l.toolbarNumberedList,
              selected: listVal == 'ordered',
              onTap: () => _toggle(quill.Attribute.ol),
            ),
            _ToolbarSeparator(color: p.divider),
            _FormatButton(
              label: 'H1',
              selected: headerLevel == 1,
              onTap: () => _toggleHeader(1),
            ),
            _FormatButton(
              label: 'H2',
              selected: headerLevel == 2,
              onTap: () => _toggleHeader(2),
            ),
            _FormatButton(
              label: 'H3',
              selected: headerLevel == 3,
              onTap: () => _toggleHeader(3),
            ),
            _ToolbarSeparator(color: p.divider),
            GlassMorphTrigger(
              builder: (_, anchor) => _FormatButton(
                icon: Icons.notification_important_outlined,
                tooltip: l.toolbarGithubAlert,
                onTap: () => _openGithubAlertSheet(anchor),
              ),
            ),
            _FormatButton(
              icon: Icons.format_quote_rounded,
              tooltip: l.toolbarBlockquote,
              selected: styles.containsKey('blockquote'),
              onTap: () => _toggle(quill.Attribute.blockQuote),
            ),
            GlassMorphTrigger(
              builder: (_, anchor) => _FormatButton(
                icon: Icons.link_rounded,
                tooltip: l.toolbarInsertLink,
                selected: styles.containsKey('link'),
                onTap: () => _openLinkSheet(anchor),
              ),
            ),
            _ToolbarSeparator(color: p.divider),
            _FormatButton(
              icon: Icons.format_align_right_rounded,
              tooltip: l.toolbarAlignRight,
              selected: physicalAlign == 'right',
              onTap: () => _togglePhysicalAlign('right'),
            ),
            _FormatButton(
              icon: Icons.format_align_center_rounded,
              tooltip: l.toolbarAlignCenter,
              selected: physicalAlign == 'center',
              onTap: () => _togglePhysicalAlign('center'),
            ),
            _FormatButton(
              icon: Icons.format_align_left_rounded,
              tooltip: l.toolbarAlignLeft,
              selected: physicalAlign == 'left',
              onTap: () => _togglePhysicalAlign('left'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorFormatButton extends StatelessWidget {
  final String tooltip;
  final Color? activeColor;
  final VoidCallback onTap;

  const _ColorFormatButton({
    required this.tooltip,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final indicator = activeColor ?? p.accent;
    final isSelected = activeColor != null;

    return Tooltip(
      message: tooltip,
      child: LiquidSpringInteraction(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        inflateOnPress: true,
        scaleDelta: 0.08,
        maxDragOffset: 3.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 34,
          width: 36,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            color: isSelected
                ? indicator.withValues(alpha: p.isLight ? 0.16 : 0.26)
                : Colors.transparent,
            border: Border.all(
              color: isSelected
                  ? indicator.withValues(alpha: 0.6)
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.format_color_text_rounded,
                size: 16,
                color: isSelected ? indicator : p.ink,
              ),
              const SizedBox(height: 1),
              Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: indicator,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassColorPickerSheetBody extends StatelessWidget {
  final List<String> hexOptions;
  final String? activeHex;

  const _GlassColorPickerSheetBody({
    required this.hexOptions,
    required this.activeHex,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.palette_outlined, color: p.accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.colorPickerTitle,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.inkMuted, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              alignment: WrapAlignment.center,
              children: [
                for (final hex in hexOptions)
                  _ColorSwatchCircle(
                    color: DiaryColorUtils.parseHex(hex)!,
                    selected: activeHex == hex,
                    onTap: () =>
                        Navigator.of(context).pop((hex: hex, reset: false)),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop((hex: null, reset: true)),
              icon: Icon(
                Icons.format_color_reset_rounded,
                size: 18,
                color: p.inkMuted,
              ),
              label: Text(
                l.colorPickerReset,
                style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatchCircle extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatchCircle({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidSpringInteraction(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      inflateOnPress: true,
      scaleDelta: 0.14,
      maxDragOffset: 3.5,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.45),
            width: selected ? 3.0 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.45),
              blurRadius: selected ? 14 : 6,
            ),
          ],
        ),
        child: selected
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
            : null,
      ),
    );
  }
}

class _FormatButton extends StatelessWidget {
  final IconData? icon;
  final String? label;
  final String? tooltip;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _FormatButton({
    this.icon,
    this.label,
    this.tooltip,
    this.selected = false,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fgColor = !enabled
        ? p.inkMuted.withValues(alpha: 0.35)
        : (selected ? p.accent : p.ink);

    final child = LiquidSpringInteraction(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(11),
      inflateOnPress: true,
      scaleDelta: 0.08,
      maxDragOffset: 3.0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 34,
        constraints: const BoxConstraints(minWidth: 34),
        padding: EdgeInsets.symmetric(horizontal: label != null ? 9 : 7),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: selected
              ? p.accent.withValues(alpha: p.isLight ? 0.16 : 0.26)
              : Colors.transparent,
          border: Border.all(
            color: selected
                ? p.accent.withValues(alpha: 0.55)
                : Colors.transparent,
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: label != null
            ? Text(
                label!,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              )
            : Icon(icon, size: 18, color: fgColor),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: child);
    }
    return child;
  }
}

class _ToolbarSeparator extends StatelessWidget {
  final Color color;

  const _ToolbarSeparator({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 20,
      color: color,
      margin: const EdgeInsets.symmetric(horizontal: 6),
    );
  }
}

class _GlassLinkSheetBody extends StatefulWidget {
  final String initialText;
  final String initialUrl;

  const _GlassLinkSheetBody({
    required this.initialText,
    required this.initialUrl,
  });

  @override
  State<_GlassLinkSheetBody> createState() => _GlassLinkSheetBodyState();
}

class _GlassLinkSheetBodyState extends State<_GlassLinkSheetBody> {
  late final TextEditingController _textCtrl;
  late final TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.initialText);
    _urlCtrl = TextEditingController(text: widget.initialUrl);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.link_rounded, color: p.accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.linkDialogTitle,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: p.inkMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _textCtrl,
                style: TextStyle(color: p.ink, fontSize: 14),
                decoration: InputDecoration(
                  labelText: l.linkDisplayText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urlCtrl,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: p.ink, fontSize: 14),
                decoration: InputDecoration(
                  labelText: l.linkUrl,
                  hintText: 'https://example.com',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.initialUrl.isNotEmpty) ...[
                    TextButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pop((text: '', url: '', remove: true)),
                      child: Text(
                        l.linkRemove,
                        style: TextStyle(color: p.danger),
                      ),
                    ),
                    const Spacer(),
                  ],
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop((
                      text: _textCtrl.text,
                      url: _urlCtrl.text,
                      remove: false,
                    )),
                    child: Text(l.linkApply),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
