import 'package:flutter/material.dart';
import '../../l10n/l10n_extension.dart';

enum DiaryMood {
  joyful('joyful', Icons.wb_sunny_rounded, Color(0xFFFFB300)),
  calm('calm', Icons.spa_rounded, Color(0xFF00C48C)),
  grateful('grateful', Icons.favorite_rounded, Color(0xFFFF2E7E)),
  excited('excited', Icons.auto_awesome_rounded, Color(0xFF8B3DFF)),
  neutral('neutral', Icons.cloud_outlined, Color(0xFF64748B)),
  tired('tired', Icons.bedtime_rounded, Color(0xFF4F46E5)),
  anxious('anxious', Icons.air_rounded, Color(0xFFFF6D00)),
  sad('sad', Icons.water_drop_rounded, Color(0xFF1A1F2B)),
  angry('angry', Icons.local_fire_department_rounded, Color(0xFFFF1E38));

  final String key;
  final IconData icon;
  final Color color;

  const DiaryMood(this.key, this.icon, this.color);

  bool get isDarkTone => this == DiaryMood.sad;

  /// Keeps obsidian/charcoal look on surfaces while keeping icons readable in dark mode.
  Color iconColorFor(bool isLight) {
    if (!isDarkTone) return color;
    return isLight ? const Color(0xFF1A1F2B) : const Color(0xFF94A3B8);
  }

  static DiaryMood? fromKey(String? value) {
    if (value == null) return null;
    for (final m in DiaryMood.values) {
      if (m.key == value) return m;
    }
    return null;
  }

  String localizedLabel(BuildContext context) {
    final l = context.l10n;
    return switch (this) {
      DiaryMood.joyful => l.moodJoyful,
      DiaryMood.calm => l.moodCalm,
      DiaryMood.grateful => l.moodGrateful,
      DiaryMood.excited => l.moodExcited,
      DiaryMood.neutral => l.moodNeutral,
      DiaryMood.tired => l.moodTired,
      DiaryMood.anxious => l.moodAnxious,
      DiaryMood.sad => l.moodSad,
      DiaryMood.angry => l.moodAngry,
    };
  }
}
