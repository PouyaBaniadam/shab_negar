import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../theme/diary_palette.dart';
import '../utils/jalali_calendar_helper.dart';
import 'liquid_glass_surface.dart';
import '../../domain/models/diary_entry.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../features/markdown/diary_media_syntax.dart';
import '../../l10n/l10n_extension.dart';

/// iOS-style 3D cylindrical wheel date picker locked to today & past dates.
/// Scrolling onto any future date dims the items, blocks action, and smoothly
/// snaps back to the latest allowed date when released.
class IosWheelDatePickerSheet extends StatefulWidget {
  final DateTime initialDate;
  final IDiaryRepository repository;

  const IosWheelDatePickerSheet({
    super.key,
    required this.initialDate,
    required this.repository,
  });

  static Future<String?> show(
    BuildContext context, {
    required DateTime initialDate,
    required IDiaryRepository repository,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => IosWheelDatePickerSheet(
        initialDate: initialDate,
        repository: repository,
      ),
    );
  }

  @override
  State<IosWheelDatePickerSheet> createState() =>
      _IosWheelDatePickerSheetState();
}

class _IosWheelDatePickerSheetState extends State<IosWheelDatePickerSheet> {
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

  late bool _isPersian;
  bool _initialized = false;
  bool _isSnapping = false;

  late int _minYear;
  late int _maxYear;
  late int _maxMonth;
  late int _maxDay;

  late int _selectedYear;
  late int _selectedMonth;
  late int _selectedDay;

  late FixedExtentScrollController _yearController;
  late FixedExtentScrollController _monthController;
  late FixedExtentScrollController _dayController;

  DiaryEntry? _previewEntry;
  bool _loadingPreview = true;
  int _lookupToken = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _isPersian = context.isPersian;
      final now = DateTime.now();
      final initial =
          widget.initialDate.isAfter(now) ? now : widget.initialDate;

      if (_isPersian) {
        final nowJ = Jalali.fromDateTime(now);
        final j = Jalali.fromDateTime(initial);
        _minYear = 1350;
        _maxYear = nowJ.year;
        _maxMonth = nowJ.month;
        _maxDay = nowJ.day;

        _selectedYear = j.year.clamp(_minYear, _maxYear);
        _selectedMonth = j.month;
        _selectedDay = j.day;
      } else {
        _minYear = 1970;
        _maxYear = now.year;
        _maxMonth = now.month;
        _maxDay = now.day;

        _selectedYear = initial.year.clamp(_minYear, _maxYear);
        _selectedMonth = initial.month;
        _selectedDay = initial.day;
      }

      _clampToToday();

      _yearController = FixedExtentScrollController(
        initialItem: _selectedYear - _minYear,
      );
      _monthController = FixedExtentScrollController(
        initialItem: _selectedMonth - 1,
      );
      _dayController = FixedExtentScrollController(
        initialItem: _selectedDay - 1,
      );

      _loadEntryPreview();
    }
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  int get _daysInSelectedMonth {
    if (_isPersian) {
      return Jalali(_selectedYear, _selectedMonth, 1).monthLength;
    }
    return DateTime(_selectedYear, _selectedMonth + 1, 0).day;
  }

  bool get _isFutureSelection {
    if (_selectedYear > _maxYear) return true;
    if (_selectedYear == _maxYear && _selectedMonth > _maxMonth) return true;
    if (_selectedYear == _maxYear &&
        _selectedMonth == _maxMonth &&
        _selectedDay > _maxDay) {
      return true;
    }
    return false;
  }

  void _clampToToday() {
    if (_selectedYear > _maxYear) _selectedYear = _maxYear;
    if (_selectedYear == _maxYear && _selectedMonth > _maxMonth) {
      _selectedMonth = _maxMonth;
    }
    final maxAllowedDay =
        (_selectedYear == _maxYear && _selectedMonth == _maxMonth)
            ? _maxDay
            : _daysInSelectedMonth;
    if (_selectedDay > maxAllowedDay) {
      _selectedDay = maxAllowedDay;
    }
  }

  String get _selectedDateKey {
    final safeDay = _selectedDay.clamp(1, _daysInSelectedMonth);
    if (_isPersian) {
      return DiaryDateKey.fromJalali(
        Jalali(_selectedYear, _selectedMonth, safeDay),
      );
    }
    return DiaryDateKey.fromDateTime(
      DateTime(_selectedYear, _selectedMonth, safeDay),
    );
  }

  void _clampDayLengthIfNeeded() {
    final maxDay = _daysInSelectedMonth;
    if (_selectedDay > maxDay) {
      _selectedDay = maxDay;
      if (_dayController.hasClients) {
        _dayController.jumpToItem(_selectedDay - 1);
      }
    }
  }

  Future<void> _snapBackIfFuture() async {
    if (_isSnapping || !_isFutureSelection) return;
    _isSnapping = true;

    try {
      final prevMonth = _selectedMonth;
      final prevDay = _selectedDay;
      _clampToToday();

      final futures = <Future<void>>[];
      const dur = Duration(milliseconds: 280);
      const curve = Curves.easeOutCubic;

      if (_selectedMonth != prevMonth && _monthController.hasClients) {
        futures.add(
          _monthController.animateToItem(
            _selectedMonth - 1,
            duration: dur,
            curve: curve,
          ),
        );
      }
      if (_selectedDay != prevDay && _dayController.hasClients) {
        futures.add(
          _dayController.animateToItem(
            _selectedDay - 1,
            duration: dur,
            curve: curve,
          ),
        );
      }

      if (mounted) setState(() {});
      if (futures.isNotEmpty) {
        await Future.wait(futures);
      }
    } finally {
      _isSnapping = false;
      if (mounted) {
        await _loadEntryPreview();
      }
    }
  }

  Future<void> _loadEntryPreview() async {
    if (_isFutureSelection) {
      if (mounted) {
        setState(() {
          _previewEntry = null;
          _loadingPreview = false;
        });
      }
      return;
    }

    final token = ++_lookupToken;
    final key = _selectedDateKey;
    setState(() => _loadingPreview = true);

    final entry = await widget.repository.getEntry(key);
    if (!mounted || token != _lookupToken) return;

    setState(() {
      _previewEntry = entry;
      _loadingPreview = false;
    });
  }

  Future<void> _jumpToToday() async {
    _isSnapping = true;
    try {
      _selectedYear = _maxYear;
      _selectedMonth = _maxMonth;
      _selectedDay = _maxDay;

      const dur = Duration(milliseconds: 320);
      const curve = Curves.easeOutCubic;
      await Future.wait([
        _yearController.animateToItem(
          _selectedYear - _minYear,
          duration: dur,
          curve: curve,
        ),
        _monthController.animateToItem(
          _selectedMonth - 1,
          duration: dur,
          curve: curve,
        ),
        _dayController.animateToItem(
          _selectedDay - 1,
          duration: dur,
          curve: curve,
        ),
      ]);
      if (mounted) setState(() {});
    } finally {
      _isSnapping = false;
      if (mounted) await _loadEntryPreview();
    }
  }

  static String _snippet(String markdown) {
    return markdown
        .replaceAll(DiaryMediaToken.inlineExtractPattern, ' ')
        .replaceAll(RegExp(r'::align\[(?:left|center|right)\]::\s*'), '')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'[#>*_`~\-\[\]()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final daysCount = _daysInSelectedMonth;
    final yearsCount = _maxYear - _minYear + 1;

    final baseStyle = TextStyle(
      fontFamily: 'Vazirmatn',
      color: p.ink,
      fontSize: 16.5,
      fontWeight: FontWeight.w600,
    );
    final disabledStyle = baseStyle.copyWith(
      color: p.inkMuted.withValues(alpha: 0.28),
    );

    final dayWheel = Expanded(
      flex: 2,
      child: CupertinoPicker(
        scrollController: _dayController,
        itemExtent: 38,
        diameterRatio: 1.18,
        squeeze: 1.15,
        useMagnifier: true,
        magnification: 1.14,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: (idx) {
          // Tactile mechanical scroll feedback mimicking iOS UI
          HapticFeedback.selectionClick();

          if (_isSnapping) return;
          setState(() => _selectedDay = idx + 1);
          _loadEntryPreview();
        },
        children: [
          for (int d = 1; d <= daysCount; d++)
            Center(
              child: Text(
                _isPersian ? DiaryDateKey.toPersianDigits('$d') : '$d',
                style: (_selectedYear == _maxYear &&
                        (_selectedMonth > _maxMonth ||
                            (_selectedMonth == _maxMonth && d > _maxDay)))
                    ? disabledStyle
                    : baseStyle,
              ),
            ),
        ],
      ),
    );

    final monthWheel = Expanded(
      flex: 3,
      child: CupertinoPicker(
        scrollController: _monthController,
        itemExtent: 38,
        diameterRatio: 1.18,
        squeeze: 1.15,
        useMagnifier: true,
        magnification: 1.14,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: (idx) {
          // Tactile mechanical scroll feedback mimicking iOS UI
          HapticFeedback.selectionClick();

          if (_isSnapping) return;
          setState(() {
            _selectedMonth = idx + 1;
            _clampDayLengthIfNeeded();
          });
          _loadEntryPreview();
        },
        children: [
          for (int m = 0; m < 12; m++)
            Center(
              child: Text(
                _isPersian ? _faMonths[m] : _enMonths[m],
                style: (_selectedYear == _maxYear && (m + 1) > _maxMonth)
                    ? disabledStyle
                    : baseStyle,
              ),
            ),
        ],
      ),
    );

    final yearWheel = Expanded(
      flex: 2,
      child: CupertinoPicker(
        scrollController: _yearController,
        itemExtent: 38,
        diameterRatio: 1.18,
        squeeze: 1.15,
        useMagnifier: true,
        magnification: 1.14,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: (idx) {
          // Tactile mechanical scroll feedback mimicking iOS UI
          HapticFeedback.selectionClick();

          if (_isSnapping) return;
          setState(() {
            _selectedYear = _minYear + idx;
            _clampDayLengthIfNeeded();
          });
          _loadEntryPreview();
        },
        children: [
          for (int i = 0; i < yearsCount; i++)
            Center(
              child: Text(
                _isPersian
                    ? DiaryDateKey.toPersianDigits('${_minYear + i}')
                    : '${_minYear + i}',
                style: baseStyle,
              ),
            ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: LiquidGlassSurface(
        borderRadius: 30,
        useBackdropGroup: false,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: p.inkMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Icon(Icons.calendar_month_rounded, color: p.accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.dateJumpTitle,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _jumpToToday,
                  child: Text(
                    l.dateJumpToday,
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 176,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollEndNotification && !_isSnapping) {
                    _snapBackIfFuture();
                  }
                  return false;
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color:
                            p.accent.withValues(alpha: p.isLight ? 0.14 : 0.20),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: p.accent.withValues(alpha: 0.40),
                          width: 1.0,
                        ),
                      ),
                    ),
                    Row(
                      children: _isPersian
                          ? [dayWheel, monthWheel, yearWheel]
                          : [monthWheel, dayWheel, yearWheel],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _buildLivePreview(p, l),
          ],
        ),
      ),
    );
  }

  Widget _buildLivePreview(DiaryPalette p, dynamic l) {
    if (_isFutureSelection) {
      return const SizedBox(height: 76);
    }

    if (_loadingPreview) {
      return const SizedBox(
        height: 76,
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final entry = _previewEntry;
    if (entry == null) {
      return LiquidGlassSurface(
        isNested: true,
        borderRadius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: p.inkMuted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.dateJumpNoEntry,
                style: TextStyle(
                  color: p.inkMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_selectedDateKey),
              child: Text(
                l.dateJumpWriteEntry,
                style: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final moodColor = entry.mood?.iconColorFor(p.isLight) ?? p.accent;
    final snippet = _snippet(entry.markdownContent);

    return LiquidGlassSurface(
      isNested: true,
      borderRadius: 18,
      tintOverride: entry.mood?.color,
      padding: const EdgeInsets.all(13),
      stretchOnTouch: true,
      onTap: () => Navigator.of(context).pop(entry.dateKey),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 44,
            margin: const EdgeInsetsDirectional.only(end: 10),
            decoration: BoxDecoration(
              color: moodColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (entry.mood != null) ...[
                      Icon(entry.mood!.icon, size: 15, color: moodColor),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        entry.title.isNotEmpty
                            ? entry.title
                            : DiaryDateKey.formatReadable(
                                entry.dateKey,
                                isPersian: _isPersian,
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (snippet.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    snippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.inkMuted, fontSize: 12.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => Navigator.of(context).pop(entry.dateKey),
            child: Text(l.dateJumpOpenEntry),
          ),
        ],
      ),
    );
  }
}
