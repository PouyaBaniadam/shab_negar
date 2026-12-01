import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;
import '../../domain/models/media_attachment.dart';
import '../../l10n/l10n_extension.dart';

class DiaryColorUtils {
  static String? normalizeHex(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim().replaceFirst('#', '').toUpperCase();
    if (clean.length == 6 && int.tryParse(clean, radix: 16) != null) {
      return '#$clean';
    }
    if (clean.length == 8 && int.tryParse(clean, radix: 16) != null) {
      return '#${clean.substring(2)}';
    }
    return null;
  }

  static Color? parseHex(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      return value != null ? Color(value) : null;
    }
    if (clean.length == 8) {
      final value = int.tryParse(clean, radix: 16);
      return value != null ? Color(value) : null;
    }
    return null;
  }
}

/// High-contrast alert styling shared between Editor, Dialogs, and Reader
/// so callouts look crisp in both Light and Dark modes.
class DiaryAlertStyle {
  final String type;
  final String label;
  final IconData icon;
  final Color accent;
  final Color background;
  final Color border;

  const DiaryAlertStyle({
    required this.type,
    required this.label,
    required this.icon,
    required this.accent,
    required this.background,
    required this.border,
  });

  static const List<String> allTypes = [
    'NOTE',
    'TIP',
    'IMPORTANT',
    'WARNING',
    'CAUTION',
  ];

  static DiaryAlertStyle of(BuildContext context, String rawType) {
    final l = context.l10n;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final type = rawType.toUpperCase();

    final (icon, lightColor, darkColor, label) = switch (type) {
      'TIP' => (
          Icons.lightbulb_outline_rounded,
          const Color(0xFF047857),
          const Color(0xFF34D399),
          l.alertTip,
        ),
      'IMPORTANT' => (
          Icons.priority_high_rounded,
          const Color(0xFF6D28D9),
          const Color(0xFFA78BFA),
          l.alertImportant,
        ),
      'WARNING' => (
          Icons.warning_amber_rounded,
          const Color(0xFFC2410C),
          const Color(0xFFFB923C),
          l.alertWarning,
        ),
      'CAUTION' => (
          Icons.report_gmailerrorred_rounded,
          const Color(0xFFB91C1C),
          const Color(0xFFF87171),
          l.alertCaution,
        ),
      _ => (
          Icons.info_outline_rounded,
          const Color(0xFF1D4ED8),
          const Color(0xFF60A5FA),
          l.alertNote,
        ),
    };

    final accent = isLight ? lightColor : darkColor;
    final background = isLight
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0.90),
          )
        : accent.withValues(alpha: 0.16);
    final border = accent.withValues(alpha: isLight ? 0.30 : 0.36);

    return DiaryAlertStyle(
      type: allTypes.contains(type) ? type : 'NOTE',
      label: label,
      icon: icon,
      accent: accent,
      background: background,
      border: border,
    );
  }
}

/// Encodes and parses inline media block tokens embedded inside Markdown.
class DiaryMediaToken {
  static final RegExp pattern = RegExp(
    r'^::media\[(audio|video|image)\|([^|\x0B\]]+)(?:\||\x0Bert\{\})([^\]]*)\]::\s*$',
  );

  static final RegExp inlineExtractPattern = RegExp(
    r'::media\[(?:audio|video|image)\|([^|\x0B\]]+)(?:\||\x0Bert\{\})[^\]]*\]::',
  );

  static Set<String> extractIds(String markdown) {
    return inlineExtractPattern
        .allMatches(markdown)
        .map((m) => m.group(1)!)
        .toSet();
  }

  static String buildRaw(String typeKey, String id, String title) {
    final safeTitle = title.replaceAll('|', '-').replaceAll(']', '');
    final joined = <String>[typeKey, id, safeTitle].join('|');
    return '::media[$joined]::';
  }

  static String encode(MediaAttachment attachment) {
    final raw = buildRaw(attachment.type.key, attachment.id, attachment.title);
    return '\n\n$raw\n\n';
  }
}

class DiaryMediaBlockSyntax extends md.BlockSyntax {
  @override
  RegExp get pattern => DiaryMediaToken.pattern;

  @override
  bool canParse(md.BlockParser parser) =>
      pattern.hasMatch(parser.current.content.trim());

  @override
  md.Node parse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content.trim())!;
    parser.advance();

    final element = md.Element.empty('diaryMedia');
    element.attributes['type'] = match.group(1)!;
    element.attributes['id'] = match.group(2)!;
    element.attributes['title'] = match.group(3) ?? '';
    return element;
  }
}

/// Parses GitHub-style callout alerts (multi-line or single-line):
/// > [!NOTE]
/// > Body text
class GithubAlertSyntax extends md.BlockSyntax {
  static final RegExp startPattern = RegExp(
    r'^>\s*(?:\*\*|\*)?\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\](?:\*\*|\*)?\s*(.*)$',
    caseSensitive: false,
  );

  @override
  RegExp get pattern => startPattern;

  @override
  bool canParse(md.BlockParser parser) =>
      pattern.hasMatch(parser.current.content.trimLeft());

  @override
  md.Node parse(md.BlockParser parser) {
    final firstLine = parser.current.content.trimLeft();
    final match = pattern.firstMatch(firstLine)!;
    final alertType = match.group(1)!.toUpperCase();
    final inlineRemainder = (match.group(2) ?? '').trim();

    parser.advance();

    final contentLines = <String>[
      if (inlineRemainder.isNotEmpty) inlineRemainder,
    ];
    while (!parser.isDone) {
      final line = parser.current.content;
      final trimmed = line.trimLeft();
      if (trimmed.isEmpty) {
        break;
      } else if (trimmed.startsWith('>')) {
        // Stop if another alert starts immediately.
        if (startPattern.hasMatch(trimmed)) break;
        contentLines.add(trimmed.replaceFirst(RegExp(r'^>\s?'), ''));
        parser.advance();
      } else {
        break;
      }
    }

    final element = md.Element.empty('githubAlert');
    element.attributes['alertType'] = alertType;
    element.attributes['rawBody'] = contentLines.join('\n').trim();
    return element;
  }
}

class DiaryAlignBlockSyntax extends md.BlockSyntax {
  static final RegExp alignPattern = RegExp(
    r'^::align\[(left|center|right)\]::\s*(.*)$',
  );

  @override
  RegExp get pattern => alignPattern;

  @override
  bool canParse(md.BlockParser parser) =>
      pattern.hasMatch(parser.current.content.trimLeft());

  @override
  md.Node parse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content.trimLeft())!;
    parser.advance();

    final element = md.Element.empty('diaryAlign');
    element.attributes['align'] = match.group(1)!;
    element.attributes['rawLine'] = match.group(2) ?? '';
    return element;
  }
}

class DiaryUnderlineInlineSyntax extends md.InlineSyntax {
  DiaryUnderlineInlineSyntax() : super(r'<u>(.*?)<\/u>');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final inner = match.group(1) ?? '';
    final children = md.InlineParser(inner, parser.document).parse();
    parser.addNode(md.Element('underline', children));
    return true;
  }
}

class DiaryColorInlineSyntax extends md.InlineSyntax {
  DiaryColorInlineSyntax()
      : super(r'<span\s+style="color:(#[0-9a-fA-F]{6,8})">(.*?)<\/span>');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final hex = match.group(1)!;
    final inner = match.group(2) ?? '';
    final children = md.InlineParser(inner, parser.document).parse();
    final element = md.Element('textColor', children);
    element.attributes['color'] = hex;
    parser.addNode(element);
    return true;
  }
}
