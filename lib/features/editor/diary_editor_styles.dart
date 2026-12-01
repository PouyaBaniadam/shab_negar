import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import '../../core/theme/diary_palette.dart';

/// Builds consistent Vazirmatn rich-text typography for QuillEditor
/// directly from DiaryPalette tokens.
class DiaryEditorStyles {
  static quill.DefaultStyles build(DiaryPalette p) {
    final baseStyle = TextStyle(
      fontFamily: 'Vazirmatn',
      color: p.ink,
      fontSize: 15,
      height: 1.7,
      fontWeight: FontWeight.w400,
    );

    return quill.DefaultStyles(
      paragraph: quill.DefaultTextBlockStyle(
        baseStyle,
        const quill.HorizontalSpacing(0, 0),
        const quill.VerticalSpacing(3, 3),
        const quill.VerticalSpacing(0, 0),
        null,
      ),
      placeHolder: quill.DefaultTextBlockStyle(
        baseStyle.copyWith(color: p.inkMuted.withValues(alpha: 0.65)),
        const quill.HorizontalSpacing(0, 0),
        const quill.VerticalSpacing(3, 3),
        const quill.VerticalSpacing(0, 0),
        null,
      ),
      h1: quill.DefaultTextBlockStyle(
        baseStyle.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        const quill.HorizontalSpacing(0, 0),
        const quill.VerticalSpacing(12, 6),
        const quill.VerticalSpacing(0, 0),
        null,
      ),
      h2: quill.DefaultTextBlockStyle(
        baseStyle.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
        const quill.HorizontalSpacing(0, 0),
        const quill.VerticalSpacing(10, 5),
        const quill.VerticalSpacing(0, 0),
        null,
      ),
      h3: quill.DefaultTextBlockStyle(
        baseStyle.copyWith(
          fontSize: 17.5,
          fontWeight: FontWeight.w600,
          height: 1.45,
        ),
        const quill.HorizontalSpacing(0, 0),
        const quill.VerticalSpacing(8, 4),
        const quill.VerticalSpacing(0, 0),
        null,
      ),
      code: quill.DefaultTextBlockStyle(
        TextStyle(
          fontFamily: 'monospace',
          color: p.isLight ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          fontSize: 13,
          height: 1.5,
        ),
        const quill.HorizontalSpacing(10, 10),
        const quill.VerticalSpacing(8, 8),
        const quill.VerticalSpacing(0, 0),
        BoxDecoration(
          color: p.isLight
              ? Colors.black.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.divider),
        ),
      ),
      inlineCode: quill.InlineCodeStyle(
        style: TextStyle(
          fontFamily: 'monospace',
          color: p.accent,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: p.accent.withValues(alpha: 0.12),
        radius: const Radius.circular(5),
      ),
      quote: quill.DefaultTextBlockStyle(
        baseStyle.copyWith(
          color: p.inkMuted,
          fontStyle: FontStyle.italic,
        ),
        const quill.HorizontalSpacing(12, 0),
        const quill.VerticalSpacing(6, 6),
        const quill.VerticalSpacing(0, 0),
        BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: p.accent, width: 3.5),
          ),
        ),
      ),
      link: TextStyle(
        color: p.accent,
        decoration: TextDecoration.underline,
        decorationColor: p.accent,
      ),
    );
  }
}
