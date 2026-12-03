import 'package:flutter/material.dart';
import '../../l10n/l10n_extension.dart';

enum DiaryMood {
  neutral('neutral', Icons.cloud_outlined, Color(0xFF64748B)),
  joyful('joyful', Icons.wb_sunny_rounded, Color(0xFFFFB300)),
  calm('calm', Icons.spa_rounded, Color(0xFF00C48C)),
  grateful('grateful', Icons.favorite_rounded, Color(0xFFFF2E7E)),
  hopeful('hopeful', Icons.wb_twilight_rounded, Color(0xFF0EA5E9)),
  inspired('inspired', Icons.tips_and_updates_rounded, Color(0xFF14B8A6)),
  excited('excited', Icons.auto_awesome_rounded, Color(0xFF8B3DFF)),
  nostalgic('nostalgic', Icons.filter_vintage_rounded, Color(0xFFE07A5F)),
  tired('tired', Icons.bedtime_rounded, Color(0xFF4F46E5)),
  anxious('anxious', Icons.air_rounded, Color(0xFFFF6D00)),
  lonely('lonely', Icons.nights_stay_rounded, Color(0xFF1E3A8A)),
  sad('sad', Icons.water_drop_rounded, Color(0xFF1A1F2B)),
  angry('angry', Icons.local_fire_department_rounded, Color(0xFFFF1E38));

  final String key;
  final IconData icon;
  final Color color;

  const DiaryMood(this.key, this.icon, this.color);

  bool get isDarkTone => this == DiaryMood.sad || this == DiaryMood.lonely;

  /// Keeps deep obsidian/sapphire look on surfaces while keeping icons readable in dark mode.
  Color iconColorFor(bool isLight) {
    if (this == DiaryMood.sad) {
      return isLight ? const Color(0xFF1A1F2B) : const Color(0xFF94A3B8);
    }
    if (this == DiaryMood.lonely) {
      return isLight ? const Color(0xFF1E3A8A) : const Color(0xFF93C5FD);
    }
    return color;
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
      DiaryMood.neutral => l.moodNeutral,
      DiaryMood.joyful => l.moodJoyful,
      DiaryMood.calm => l.moodCalm,
      DiaryMood.grateful => l.moodGrateful,
      DiaryMood.hopeful => l.moodHopeful,
      DiaryMood.inspired => l.moodInspired,
      DiaryMood.excited => l.moodExcited,
      DiaryMood.nostalgic => l.moodNostalgic,
      DiaryMood.tired => l.moodTired,
      DiaryMood.anxious => l.moodAnxious,
      DiaryMood.lonely => l.moodLonely,
      DiaryMood.sad => l.moodSad,
      DiaryMood.angry => l.moodAngry,
    };
  }
}
