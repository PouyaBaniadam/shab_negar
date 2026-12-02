import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../core/theme/diary_palette.dart';
import '../../../core/utils/jalali_calendar_helper.dart';
import '../../../core/widgets/liquid_glass_surface.dart';
import '../../../core/widgets/liquid_spring_interaction.dart';
import '../../../domain/models/mood.dart';
import '../../../l10n/l10n_extension.dart';

/// Adaptive calendar card: renders Jalali in Persian (`fa`) and Gregorian in
/// English (`en`), locks future dates, and provides elastic spring feedback on
/// navigation controls and date cells.
class JalaliCalendarCard extends StatelessWidget {
  final DateTime focusedDate;
  final Map<String, DiaryMood?> indicators;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<String> onDayTap;
  final VoidCallback? onOpenDateWheel;

  const JalaliCalendarCard({
    super.key,
    required this.focusedDate,
    required this.indicators,
    required this.onMonthChanged,
    required this.onDayTap,
    this.onOpenDateWheel,
  });

  static const _faMonths = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static const _enMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _faWeekdays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
  static const _enWeekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  bool _canStepNext(bool isPersian) {
    final now = DateTime.now();
    if (isPersian) {
      final nowJ = Jalali.fromDateTime(now);
      final j = Jalali.fromDateTime(focusedDate);
      return j.year < nowJ.year ||
          (j.year == nowJ.year && j.month < nowJ.month);
    }
    return focusedDate.year < now.year ||
        (focusedDate.year == now.year && focusedDate.month < now.month);
  }

  void _stepMonth(bool isPersian, int delta) {
    if (delta > 0 && !_canStepNext(isPersian)) return;

    if (isPersian) {
      final j = Jalali.fromDateTime(focusedDate);
      var year = j.year;
      var month = j.month + delta;
      if (month > 12) {
        month = 1;
        year++;
      } else if (month < 1) {
        month = 12;
        year--;
      }
      onMonthChanged(Jalali(year, month, 1).toDateTime());
    } else {
      onMonthChanged(DateTime(focusedDate.year, focusedDate.month + delta, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isPersian = context.isPersian;
    final todayKey = DiaryDateKey.todayKey();
    final canGoNext = _canStepNext(isPersian);

    late final String headerTitle;
    late final List<String> weekdays;
    late final int leadingEmpty;
    late final int daysInMonth;
    late final String Function(int day) keyForDay;

    if (isPersian) {
      final j = Jalali.fromDateTime(focusedDate);
      final firstOfMonth = Jalali(j.year, j.month, 1);
      headerTitle =
          '${_faMonths[j.month - 1]} ${DiaryDateKey.toPersianDigits('${j.year}')}';
      weekdays = _faWeekdays;
      leadingEmpty = firstOfMonth.weekDay - 1;
      daysInMonth = j.monthLength;
      keyForDay =
          (day) => DiaryDateKey.fromJalali(Jalali(j.year, j.month, day));
    } else {
      final firstOfMonth = DateTime(focusedDate.year, focusedDate.month, 1);
      headerTitle = '${_enMonths[focusedDate.month - 1]} ${focusedDate.year}';
      weekdays = _enWeekdays;
      leadingEmpty = firstOfMonth.weekday % 7;
      daysInMonth = DateTime(focusedDate.year, focusedDate.month + 1, 0).day;
      keyForDay = (day) => DiaryDateKey.fromDateTime(
            DateTime(focusedDate.year, focusedDate.month, day),
          );
    }

    final totalCells = leadingEmpty + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return LiquidGlassSurface.hero(
      borderRadius: 26,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              LiquidGlassSurface.grouped(
                isCircular: true,
                onTap: () => _stepMonth(isPersian, -1),
                child: SizedBox.square(
                  dimension: 34,
                  child:
                      Icon(Icons.chevron_left_rounded, color: p.ink, size: 22),
                ),
              ),
              Expanded(
                child: Center(
                  child: LiquidGlassSurface.grouped(
                    borderRadius: 16,
                    onTap: onOpenDateWheel,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          headerTitle,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (onOpenDateWheel != null) ...[
                          const SizedBox(width: 5),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 17,
                            color: p.accent,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: canGoNext ? 1.0 : 0.35,
                child: LiquidGlassSurface.grouped(
                  isCircular: true,
                  onTap: canGoNext ? () => _stepMonth(isPersian, 1) : null,
                  child: SizedBox.square(
                    dimension: 34,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: p.ink,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final wd in weekdays)
                Expanded(
                  child: Text(
                    wd,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (int row = 0; row < rowCount; row++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  for (int col = 0; col < 7; col++)
                    Expanded(
                      child: Builder(
                        builder: (_) {
                          final index = row * 7 + col;
                          final day = index - leadingEmpty + 1;
                          if (day < 1 || day > daysInMonth) {
                            return const SizedBox(height: 40);
                          }

                          final key = keyForDay(day);
                          final isFuture = key.compareTo(todayKey) > 0;
                          final isToday = key == todayKey;
                          final hasEntry =
                              !isFuture && indicators.containsKey(key);
                          final mood = isFuture ? null : indicators[key];
                          final cellColor = mood?.color ?? p.accent;
                          final dotColor =
                              mood?.iconColorFor(p.isLight) ?? p.accent;
                          final dayText = isPersian
                              ? DiaryDateKey.toPersianDigits('$day')
                              : '$day';

                          final cell = Container(
                            height: 40,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              color: isFuture
                                  ? Colors.transparent
                                  : isToday
                                      ? p.accent.withValues(
                                          alpha: p.isLight ? 0.22 : 0.30,
                                        )
                                      : (hasEntry
                                          ? cellColor.withValues(
                                              alpha: (mood?.isDarkTone ?? false)
                                                  ? (p.isLight ? 0.22 : 0.55)
                                                  : (p.isLight ? 0.16 : 0.22),
                                            )
                                          : Colors.transparent),
                              border: isToday
                                  ? Border.all(color: p.accent, width: 1.3)
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  dayText,
                                  style: TextStyle(
                                    color: isFuture
                                        ? p.inkMuted.withValues(alpha: 0.28)
                                        : (isToday ? p.accent : p.ink),
                                    fontSize: 13.5,
                                    fontWeight: isToday || hasEntry
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  width: 5.5,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: hasEntry
                                        ? dotColor
                                        : Colors.transparent,
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (isFuture) return cell;

                          return LiquidSpringInteraction(
                            onTap: () => onDayTap(key),
                            borderRadius: BorderRadius.circular(13),
                            inflateOnPress: true,
                            scaleDelta: 0.08,
                            maxDragOffset: 2.5,
                            child: cell,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
