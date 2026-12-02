import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/quill_delta.dart' as quill_delta;
import '../../domain/models/media_attachment.dart';
import '../markdown/diary_media_syntax.dart';

/// Maps between physical alignments ('right' / 'center' / 'left') and
/// flutter_quill's logical alignment attributes (which invert left/right in RTL).
class DiaryAlignmentHelper {
  static String? quillValueToPhysical(String? quillVal, {required bool isRtl}) {
    if (quillVal == null) return null;
    if (quillVal == 'center') return 'center';
    if (!isRtl) return quillVal;
    if (quillVal == 'left') return 'right';
    if (quillVal == 'right') return 'left';
    return quillVal;
  }

  static String? physicalToQuillValue(String? physical, {required bool isRtl}) {
    if (physical == null) return null;
    if (physical == 'center') return 'center';
    if (!isRtl) return physical;
    if (physical == 'right') return 'left';
    if (physical == 'left') return 'right';
    return physical;
  }

  static quill.Attribute<String> quillAttributeForPhysical(
    String physical, {
    required bool isRtl,
  }) {
    final mapped = physicalToQuillValue(physical, isRtl: isRtl) ?? physical;
    return quill.Attribute<String>('align', quill.AttributeScope.block, mapped);
  }
}

/// Bidirectional codec translating between a live Quill WYSIWYG Document
/// (media, alerts, colors, dividers, physical alignment) and clean Markdown.
class DiaryDocumentCodec {
  static const String mediaEmbedKey = 'diary_media';
  static const String dividerEmbedKey = 'divider';
  static const String alertEmbedKey = 'diary_alert';

  static String encodeMediaPayload({
    required String id,
    required MediaType type,
    required String title,
  }) {
    return jsonEncode({'id': id, 'type': type.key, 'title': title});
  }

  static ({String id, MediaType type, String title}) decodeMediaPayload(
    dynamic rawData,
  ) {
    Map<String, dynamic> map = {};
    if (rawData is String) {
      try {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) map = decoded;
      } catch (_) {}
    } else if (rawData is Map) {
      map = Map<String, dynamic>.from(rawData);
    }

    return (
      id: (map['id'] ?? '').toString(),
      type: MediaType.fromKey((map['type'] ?? 'image').toString()),
      title: (map['title'] ?? '').toString(),
    );
  }

  static String encodeAlertPayload({
    required String type,
    required String body,
  }) {
    return jsonEncode({'type': type.toUpperCase(), 'body': body});
  }

  static ({String type, String body}) decodeAlertPayload(dynamic rawData) {
    Map<String, dynamic> map = {};
    if (rawData is String) {
      try {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) map = decoded;
      } catch (_) {}
    } else if (rawData is Map) {
      map = Map<String, dynamic>.from(rawData);
    }

    return (
      type: (map['type'] ?? 'NOTE').toString().toUpperCase(),
      body: (map['body'] ?? '').toString(),
    );
  }

  /// Finds the true Delta offset of a custom embed inside [document],
  /// bypassing flutter_quill's `node.documentOffset == 0` bug on Embeds.
  static ({
    int offset,
    bool prevIsNewline,
    bool nextIsNewline,
    int docLength,
  })? findCustomEmbed(
    quill.Document document, {
    required String embedKey,
    required bool Function(dynamic payload) matches,
  }) {
    final ops = document.toDelta().toList();
    final docLen = document.length;

    int offset = 0;
    String? prevChar;

    for (int i = 0; i < ops.length; i++) {
      final op = ops[i];
      if (!op.isInsert) continue;
      final data = op.data;

      if (data is String) {
        if (data.isNotEmpty) {
          prevChar = data[data.length - 1];
        }
        offset += data.length;
        continue;
      }

      if (data is Map) {
        dynamic customData = data['custom'] ?? data;
        if (customData is String) {
          try {
            customData = jsonDecode(customData);
          } catch (_) {}
        }

        if (customData is Map &&
            customData.containsKey(embedKey) &&
            matches(customData[embedKey])) {
          bool nextIsNewline = false;
          for (int j = i + 1; j < ops.length; j++) {
            final nextOp = ops[j];
            if (!nextOp.isInsert) continue;
            if (nextOp.data is String) {
              final nextStr = nextOp.data as String;
              if (nextStr.isNotEmpty) {
                nextIsNewline = nextStr[0] == '\n';
                break;
              }
            } else {
              break;
            }
          }
          return (
            offset: offset,
            prevIsNewline: prevChar == '\n',
            nextIsNewline: nextIsNewline,
            docLength: docLen,
          );
        }

        prevChar = null;
        offset += 1;
      }
    }

    return null;
  }

  /// Deletes the matching custom embed (and its dedicated line newline if safe).
  static bool removeCustomEmbed(
    quill.QuillController controller, {
    required String embedKey,
    required bool Function(dynamic payload) matches,
  }) {
    final found = findCustomEmbed(
      controller.document,
      embedKey: embedKey,
      matches: matches,
    );
    if (found == null) return false;

    final canDropLineNewline = found.nextIsNewline &&
        ((found.offset == 0 && found.offset + 2 < found.docLength) ||
            (found.offset > 0 && found.prevIsNewline));
    final deleteLen = canDropLineNewline ? 2 : 1;
    final remainingLen =
        (found.docLength - deleteLen).clamp(1, found.docLength);
    final nextCaret = found.offset.clamp(0, remainingLen - 1);

    controller.replaceText(
      found.offset,
      deleteLen,
      '',
      TextSelection.collapsed(offset: nextCaret),
    );
    return true;
  }

  /// Replaces the matching custom embed's payload at its true document offset.
  static bool replaceCustomEmbed(
    quill.QuillController controller, {
    required String embedKey,
    required bool Function(dynamic payload) matches,
    required String newPayload,
  }) {
    final found = findCustomEmbed(
      controller.document,
      embedKey: embedKey,
      matches: matches,
    );
    if (found == null) return false;

    controller.replaceText(
      found.offset,
      1,
      quill.BlockEmbed.custom(quill.CustomBlockEmbed(embedKey, newPayload)),
      TextSelection.collapsed(
        offset: (found.offset + 1).clamp(0, controller.document.length),
      ),
    );
    return true;
  }

  /// Converts a Quill Document into portable Markdown.
  static String toMarkdown(quill.Document document, {required bool isRtl}) {
    if (document.isEmpty()) return '';

    final delta = document.toDelta();
    final lines = <String>[];
    final currentLine = StringBuffer();
    int orderedCounter = 0;

    void flushLine(Map<String, dynamic>? lineAttrs) {
      final rawLine = currentLine.toString();
      currentLine.clear();

      if (lineAttrs == null || lineAttrs.isEmpty) {
        orderedCounter = 0;
        lines.add(rawLine);
        return;
      }

      final physicalAlign = DiaryAlignmentHelper.quillValueToPhysical(
        lineAttrs['align']?.toString(),
        isRtl: isRtl,
      );
      final alignPrefix = (physicalAlign == 'left' ||
              physicalAlign == 'center' ||
              physicalAlign == 'right')
          ? '::align[$physicalAlign]:: '
          : '';

      String formattedLine = rawLine;
      final headerLevel = lineAttrs['header'];
      final listType = lineAttrs['list']?.toString();

      if (headerLevel != null) {
        orderedCounter = 0;
        final lvl = headerLevel is int
            ? headerLevel
            : (int.tryParse(headerLevel.toString()) ?? 1);
        final hashes = '#' * lvl.clamp(1, 3);
        formattedLine = '$hashes $rawLine';
      } else if (lineAttrs.containsKey('blockquote')) {
        orderedCounter = 0;
        formattedLine = '> $rawLine';
      } else if (listType != null) {
        switch (listType) {
          case 'bullet':
            orderedCounter = 0;
            formattedLine = '- $rawLine';
          case 'ordered':
            orderedCounter++;
            formattedLine = '$orderedCounter. $rawLine';
          case 'checked':
            orderedCounter = 0;
            formattedLine = '- [x] $rawLine';
          case 'unchecked':
            orderedCounter = 0;
            formattedLine = '- [ ] $rawLine';
        }
      } else {
        orderedCounter = 0;
      }

      if (formattedLine.trim().isEmpty) {
        lines.add('');
      } else {
        lines.add('$alignPrefix$formattedLine');
      }
    }

    for (final op in delta.toList()) {
      if (!op.isInsert) continue;

      if (op.data is Map) {
        if (currentLine.isNotEmpty) {
          flushLine(null);
        }
        orderedCounter = 0;

        final dataMap = op.data as Map;
        dynamic customData = dataMap['custom'] ?? dataMap;
        if (customData is String) {
          try {
            customData = jsonDecode(customData);
          } catch (_) {}
        }

        if (customData is Map) {
          if (customData.containsKey(mediaEmbedKey)) {
            final meta = decodeMediaPayload(customData[mediaEmbedKey]);
            lines.add(
              DiaryMediaToken.buildRaw(meta.type.key, meta.id, meta.title),
            );
          } else if (customData.containsKey(dividerEmbedKey)) {
            lines.add('---');
          } else if (customData.containsKey(alertEmbedKey)) {
            final meta = decodeAlertPayload(customData[alertEmbedKey]);
            if (lines.isNotEmpty && lines.last.trim().isNotEmpty) {
              lines.add('');
            }
            lines.add('> [!${meta.type}]');
            if (meta.body.isNotEmpty) {
              for (final bodyLine in meta.body.split('\n')) {
                lines.add('> $bodyLine');
              }
            }
            lines.add('');
          }
        }
        continue;
      }

      if (op.data is String) {
        final text = op.data as String;
        final attrs = op.attributes;
        final parts = text.split('\n');

        for (int i = 0; i < parts.length; i++) {
          final segment = parts[i];
          if (segment.isNotEmpty) {
            currentLine.write(_wrapInline(segment, attrs));
          }

          final isTerminatedByNewline = i < parts.length - 1;
          if (isTerminatedByNewline) {
            final isLastNewlineOfOp = i == parts.length - 2;
            flushLine(isLastNewlineOfOp ? attrs : null);
          }
        }
      }
    }

    if (currentLine.isNotEmpty) {
      flushLine(null);
    }

    return lines.join('\n').trim();
  }

  static String _wrapInline(String text, Map<String, dynamic>? attrs) {
    if (attrs == null || attrs.isEmpty || text.trim().isEmpty) return text;

    final leading = text.length - text.trimLeft().length;
    final trailing = text.length - text.trimRight().length;
    final prefix = text.substring(0, leading);
    final suffix = trailing > 0 ? text.substring(text.length - trailing) : '';
    var core = text.trim();

    if (attrs.containsKey('code')) {
      core = '`$core`';
    }
    final normalizedColor =
        DiaryColorUtils.normalizeHex(attrs['color']?.toString());
    if (normalizedColor != null) {
      core = '<span style="color:$normalizedColor">$core</span>';
    }
    if (attrs.containsKey('underline')) {
      core = '<u>$core</u>';
    }
    if (attrs.containsKey('bold')) {
      core = '**$core**';
    }
    if (attrs.containsKey('italic')) {
      core = '*$core*';
    }
    if (attrs.containsKey('strike')) {
      core = '~~$core~~';
    }
    if (attrs.containsKey('link')) {
      core = '[$core](${attrs['link']})';
    }

    return '$prefix$core$suffix';
  }

  /// Parses stored Markdown back into a live Quill Document with full embeds.
  static quill.Document fromMarkdown(String markdown, {required bool isRtl}) {
    final trimmed = markdown.trim();
    if (trimmed.isEmpty) return quill.Document();

    final delta = quill_delta.Delta();
    final rawLines = trimmed.replaceAll('\r\n', '\n').split('\n');

    final orderedRegex = RegExp(r'^\d+\.\s+');
    final headingRegex = RegExp(r'^(#{1,3})\s+(.*)$');

    for (int i = 0; i < rawLines.length; i++) {
      final line = rawLines[i];
      final lineTrimmed = line.trim();

      final alertMatch =
          GithubAlertSyntax.startPattern.firstMatch(line.trimLeft());
      if (alertMatch != null) {
        final alertType = alertMatch.group(1)!.toUpperCase();
        final remainder = (alertMatch.group(2) ?? '').trim();
        final bodyLines = <String>[if (remainder.isNotEmpty) remainder];

        while (i + 1 < rawLines.length) {
          final nextTrimmed = rawLines[i + 1].trimLeft();
          if (nextTrimmed.isEmpty) break;
          if (nextTrimmed.startsWith('>') &&
              !GithubAlertSyntax.startPattern.hasMatch(nextTrimmed)) {
            bodyLines.add(nextTrimmed.replaceFirst(RegExp(r'^>\s?'), ''));
            i++;
          } else {
            break;
          }
        }

        final payload = encodeAlertPayload(
          type: alertType,
          body: bodyLines.join('\n').trim(),
        );
        delta.insert(
          quill.BlockEmbed.custom(
            quill.CustomBlockEmbed(alertEmbedKey, payload),
          ).toJson(),
        );
        delta.insert('\n');
        continue;
      }

      final mediaMatch = DiaryMediaToken.pattern.firstMatch(lineTrimmed);
      if (mediaMatch != null) {
        final payload = encodeMediaPayload(
          type: MediaType.fromKey(mediaMatch.group(1)!),
          id: mediaMatch.group(2)!,
          title: mediaMatch.group(3) ?? '',
        );
        delta.insert(
          quill.BlockEmbed.custom(
            quill.CustomBlockEmbed(mediaEmbedKey, payload),
          ).toJson(),
        );
        delta.insert('\n');
        continue;
      }

      if (lineTrimmed == '---' || lineTrimmed == '***') {
        delta.insert(
          quill.BlockEmbed.custom(
            const quill.CustomBlockEmbed(dividerEmbedKey, 'hr'),
          ).toJson(),
        );
        delta.insert('\n');
        continue;
      }

      final blockAttrs = <String, dynamic>{};
      String body = line;

      final alignMatch =
          DiaryAlignBlockSyntax.alignPattern.firstMatch(body.trimLeft());
      if (alignMatch != null) {
        final mapped = DiaryAlignmentHelper.physicalToQuillValue(
          alignMatch.group(1)!,
          isRtl: isRtl,
        );
        if (mapped != null) blockAttrs['align'] = mapped;
        body = alignMatch.group(2) ?? '';
      }

      final headingMatch = headingRegex.firstMatch(body);
      if (headingMatch != null) {
        blockAttrs['header'] = headingMatch.group(1)!.length;
        body = headingMatch.group(2)!;
      } else if (body.startsWith('> ')) {
        blockAttrs['blockquote'] = true;
        body = body.substring(2);
      } else if (body == '>') {
        blockAttrs['blockquote'] = true;
        body = '';
      } else if (body.startsWith('- [x] ') || body.startsWith('- [X] ')) {
        blockAttrs['list'] = 'checked';
        body = body.substring(6);
      } else if (body.startsWith('- [ ] ')) {
        blockAttrs['list'] = 'unchecked';
        body = body.substring(6);
      } else if (body.startsWith('- ') || body.startsWith('* ')) {
        blockAttrs['list'] = 'bullet';
        body = body.substring(2);
      } else if (orderedRegex.hasMatch(body)) {
        blockAttrs['list'] = 'ordered';
        body = body.replaceFirst(orderedRegex, '');
      }

      _appendInlineMarkdown(delta, body);
      delta.insert('\n', blockAttrs.isEmpty ? null : blockAttrs);
    }

    if (delta.isEmpty) {
      delta.insert('\n');
    }

    return quill.Document.fromDelta(delta);
  }

  static final RegExp _inlineRegex = RegExp(
    r'\[([^\]]+)\]\(([^)]+)\)'
    r'|<span\s+style="color:(#[0-9a-fA-F]{6,8})">(.*?)<\/span>'
    r'|<u>(.*?)<\/u>'
    r'|`([^`]+)`'
    r'|\*\*([^*]+)\*\*'
    r'|~~([^~]+)~~'
    r'|\*([^*]+)\*',
  );

  static void _appendInlineMarkdown(
    quill_delta.Delta delta,
    String text, {
    Map<String, dynamic>? inheritedAttrs,
  }) {
    if (text.isEmpty) return;

    int lastEnd = 0;
    for (final match in _inlineRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        delta.insert(text.substring(lastEnd, match.start), inheritedAttrs);
      }

      final nextAttrs = <String, dynamic>{...?inheritedAttrs};

      if (match.group(1) != null && match.group(2) != null) {
        nextAttrs['link'] = match.group(2)!;
        _appendInlineMarkdown(delta, match.group(1)!,
            inheritedAttrs: nextAttrs);
      } else if (match.group(3) != null && match.group(4) != null) {
        nextAttrs['color'] = match.group(3)!;
        _appendInlineMarkdown(delta, match.group(4)!,
            inheritedAttrs: nextAttrs);
      } else if (match.group(5) != null) {
        nextAttrs['underline'] = true;
        _appendInlineMarkdown(delta, match.group(5)!,
            inheritedAttrs: nextAttrs);
      } else if (match.group(6) != null) {
        nextAttrs['code'] = true;
        delta.insert(match.group(6)!, nextAttrs);
      } else if (match.group(7) != null) {
        nextAttrs['bold'] = true;
        _appendInlineMarkdown(delta, match.group(7)!,
            inheritedAttrs: nextAttrs);
      } else if (match.group(8) != null) {
        nextAttrs['strike'] = true;
        _appendInlineMarkdown(delta, match.group(8)!,
            inheritedAttrs: nextAttrs);
      } else if (match.group(9) != null) {
        nextAttrs['italic'] = true;
        _appendInlineMarkdown(delta, match.group(9)!,
            inheritedAttrs: nextAttrs);
      }

      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      delta.insert(text.substring(lastEnd), inheritedAttrs);
    }
  }
}
