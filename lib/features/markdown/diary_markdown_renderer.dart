import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/media_attachment.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/l10n_extension.dart';
import '../media/media_dialogs.dart';
import 'diary_media_syntax.dart';

class DiaryMarkdownRenderer extends StatelessWidget {
  final String markdown;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;
  final WrapAlignment? alignmentOverride;
  final bool selectable;

  const DiaryMarkdownRenderer({
    super.key,
    required this.markdown,
    required this.repository,
    required this.vaultService,
    this.alignmentOverride,
    this.selectable = false,
  });

  static md.ExtensionSet _buildExtensionSet() {
    return md.ExtensionSet(
      [
        DiaryMediaBlockSyntax(),
        DiaryAlignBlockSyntax(),
        GithubAlertSyntax(),
        ...md.ExtensionSet.gitHubFlavored.blockSyntaxes,
      ],
      [
        DiaryColorInlineSyntax(),
        DiaryUnderlineInlineSyntax(),
        ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
      ],
    );
  }

  static MarkdownStyleSheet _buildStyleSheet(
    DiaryPalette p, {
    WrapAlignment? align,
  }) {
    final sheet = MarkdownStyleSheet(
      p: TextStyle(fontSize: 15, height: 1.75, color: p.ink),
      h1: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: p.ink),
      h2: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.ink),
      h3: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: p.ink),
      strong: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
      em: TextStyle(fontStyle: FontStyle.italic, color: p.ink),
      del: TextStyle(
        decoration: TextDecoration.lineThrough,
        color: p.inkMuted,
      ),
      blockquote: TextStyle(
        color: p.inkMuted,
        fontStyle: FontStyle.italic,
        height: 1.6,
      ),
      blockquoteDecoration: BoxDecoration(
        color: p.glassTint.withValues(alpha: p.isLight ? 0.35 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: BorderDirectional(
          start: BorderSide(color: p.accent, width: 3.5),
        ),
      ),
      code: TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        color: p.accent,
        backgroundColor: p.accent.withValues(alpha: 0.12),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.divider, width: 1.2)),
      ),
    );

    if (align == null) return sheet;
    return sheet.copyWith(
      textAlign: align,
      h1Align: align,
      h2Align: align,
      h3Align: align,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return MarkdownBody(
      data: markdown,
      selectable: selectable,
      extensionSet: _buildExtensionSet(),
      checkboxBuilder: (checked) {
        final active = checked;
        return Container(
          width: 20,
          height: 20,
          margin: const EdgeInsetsDirectional.only(end: 8, top: 2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: active
                ? LinearGradient(colors: [p.accent, p.accentSecondary])
                : null,
            border: Border.all(
              color: active ? p.accent : p.inkMuted.withValues(alpha: 0.45),
              width: 1.8,
            ),
          ),
          child: active
              ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
              : null,
        );
      },
      styleSheet: _buildStyleSheet(p, align: alignmentOverride),
      builders: {
        'diaryMedia': _DiaryMediaElementBuilder(
          repository: repository,
          vaultService: vaultService,
        ),
        'githubAlert': _GithubAlertElementBuilder(
          repository: repository,
          vaultService: vaultService,
        ),
        'diaryAlign': _DiaryAlignElementBuilder(
          repository: repository,
          vaultService: vaultService,
        ),
        'underline': _RichInlineElementBuilder(),
        'textColor': _RichInlineElementBuilder(),
      },
    );
  }
}

/// Recursively renders nested inline styles (color, underline, bold, italic,
/// strikethrough, inline code) inside custom inline Markdown elements.
class _RichInlineElementBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final p = context.palette;
    final base = preferredStyle ??
        parentStyle ??
        TextStyle(fontSize: 15, height: 1.75, color: p.ink);

    return Text.rich(_nodeToSpan(element, base, p));
  }

  InlineSpan _nodeToSpan(md.Node node, TextStyle style, DiaryPalette p) {
    if (node is md.Text) {
      return TextSpan(text: node.text, style: style);
    }
    if (node is md.Element) {
      var nextStyle = style;
      switch (node.tag) {
        case 'textColor':
          final c = DiaryColorUtils.parseHex(node.attributes['color']);
          if (c != null) nextStyle = nextStyle.copyWith(color: c);
        case 'underline':
          nextStyle = nextStyle.copyWith(
            decoration: TextDecoration.underline,
            decorationColor: nextStyle.color,
          );
        case 'strong':
          nextStyle = nextStyle.copyWith(fontWeight: FontWeight.w700);
        case 'em':
          nextStyle = nextStyle.copyWith(fontStyle: FontStyle.italic);
        case 'del':
          nextStyle = nextStyle.copyWith(
            decoration: TextDecoration.lineThrough,
          );
        case 'code':
          nextStyle = nextStyle.copyWith(
            fontFamily: 'monospace',
            fontSize: 13,
            backgroundColor: p.accent.withValues(alpha: 0.12),
          );
      }

      final children = node.children;
      if (children == null || children.isEmpty) {
        return TextSpan(text: node.textContent, style: nextStyle);
      }
      return TextSpan(
        style: nextStyle,
        children: [
          for (final child in children) _nodeToSpan(child, nextStyle, p),
        ],
      );
    }
    return const TextSpan();
  }
}

class _DiaryAlignElementBuilder extends MarkdownElementBuilder {
  final IDiaryRepository repository;
  final MediaVaultService vaultService;

  _DiaryAlignElementBuilder({
    required this.repository,
    required this.vaultService,
  });

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final alignKey = element.attributes['align'] ?? 'right';
    final rawLine = element.attributes['rawLine'] ?? '';
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final wrapAlign = switch (alignKey) {
      'center' => WrapAlignment.center,
      'right' => isRtl ? WrapAlignment.start : WrapAlignment.end,
      'left' => isRtl ? WrapAlignment.end : WrapAlignment.start,
      _ => WrapAlignment.start,
    };

    return SizedBox(
      width: double.infinity,
      child: DiaryMarkdownRenderer(
        markdown: rawLine,
        repository: repository,
        vaultService: vaultService,
        alignmentOverride: wrapAlign,
      ),
    );
  }
}

class _GithubAlertElementBuilder extends MarkdownElementBuilder {
  final IDiaryRepository repository;
  final MediaVaultService vaultService;

  _GithubAlertElementBuilder({
    required this.repository,
    required this.vaultService,
  });

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final type = (element.attributes['alertType'] ?? 'NOTE').toUpperCase();
    final rawBody = element.attributes['rawBody'] ?? '';
    final style = DiaryAlertStyle.of(context, type);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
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
                    padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(style.icon, size: 17, color: style.accent),
                            const SizedBox(width: 7),
                            Text(
                              style.label,
                              style: TextStyle(
                                color: style.accent,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                        if (rawBody.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          DiaryMarkdownRenderer(
                            markdown: rawBody,
                            repository: repository,
                            vaultService: vaultService,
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
    );
  }
}

class _DiaryMediaElementBuilder extends MarkdownElementBuilder {
  final IDiaryRepository repository;
  final MediaVaultService vaultService;

  _DiaryMediaElementBuilder({
    required this.repository,
    required this.vaultService,
  });

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final type = MediaType.fromKey(element.attributes['type'] ?? 'image');
    final id = element.attributes['id'] ?? '';
    final fallbackTitle = element.attributes['title'] ?? '';

    return _InlineMediaCard(
      mediaId: id,
      mediaType: type,
      fallbackTitle: fallbackTitle,
      repository: repository,
      vaultService: vaultService,
    );
  }
}

class _InlineMediaCard extends StatefulWidget {
  final String mediaId;
  final MediaType mediaType;
  final String fallbackTitle;
  final IDiaryRepository repository;
  final MediaVaultService vaultService;

  const _InlineMediaCard({
    required this.mediaId,
    required this.mediaType,
    required this.fallbackTitle,
    required this.repository,
    required this.vaultService,
  });

  @override
  State<_InlineMediaCard> createState() => _InlineMediaCardState();
}

class _InlineMediaCardState extends State<_InlineMediaCard> {
  late final Future<({MediaAttachment? meta, File? file})> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = _resolve();
  }

  Future<({MediaAttachment? meta, File? file})> _resolve() async {
    final meta = await widget.repository.getMediaById(widget.mediaId);
    if (meta == null) return (meta: null, file: null);
    final file = await widget.vaultService.resolveFile(meta.relativePath);
    if (!await file.exists()) return (meta: meta, file: null);
    return (meta: meta, file: file);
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

        return LiquidGlassSurface(
          isNested: true,
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 18,
          stretchOnTouch: file != null,
          onTap: file == null
              ? null
              : () => _openMediaDialog(context, widget.mediaType, file, title),
          child: Row(
            children: [
              if (widget.mediaType == MediaType.image && file != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    file,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    cacheWidth: 144,
                  ),
                )
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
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
                              snapshot.connectionState == ConnectionState.done
                          ? l.mediaMissingFile
                          : actionLabel,
                      style: TextStyle(
                        color: p.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.inkMuted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.open_in_full_rounded, size: 18, color: p.inkMuted),
            ],
          ),
        );
      },
    );
  }

  void _openMediaDialog(
    BuildContext context,
    MediaType type,
    File file,
    String title,
  ) {
    switch (type) {
      case MediaType.audio:
        MediaDialogs.showAudio(context, file: file, title: title);
      case MediaType.video:
        MediaDialogs.showVideo(context, file: file, title: title);
      case MediaType.image:
        MediaDialogs.showImage(context, file: file, title: title);
    }
  }
}
