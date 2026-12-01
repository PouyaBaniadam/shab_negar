import 'package:shamsi_date/shamsi_date.dart';

/// Pure algorithmic calendar utilities.
/// Stores all database keys as canonical Gregorian ISO dates (YYYY-MM-DD)
/// and converts cleanly to/from Jalali (Persian) without yearly updates.
class DiaryDateKey {
  static String fromDateTime(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String fromJalali(Jalali j) => fromDateTime(j.toDateTime());

  static DateTime toDateTime(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static Jalali toJalali(String key) => Jalali.fromDateTime(toDateTime(key));

  static String todayKey() => fromDateTime(DateTime.now());

  static String formatReadable(String key, {required bool isPersian}) {
    if (isPersian) {
      final j = toJalali(key);
      final f = j.formatter;
      return '${f.wN}، ${toPersianDigits(f.d)} ${f.mN} ${toPersianDigits(f.yyyy)}';
    }
    final dt = toDateTime(key);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  static String toPersianDigits(String input) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var out = input;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(en[i], fa[i]);
    }
    return out;
  }
}

class CalendarDayCell {
  final String? dateKey;
  final int? displayDay;
  final bool isToday;

  const CalendarDayCell({
    this.dateKey,
    this.displayDay,
    this.isToday = false,
  });

  bool get isEmpty => dateKey == null;
}

class JalaliMonthGrid {
  static List<CalendarDayCell> buildMonth(int jalaliYear, int jalaliMonth) {
    final firstDay = Jalali(jalaliYear, jalaliMonth, 1);
    final totalDays = firstDay.monthLength;
    // In shamsi_date: 1 = Saturday (Shanbe), ..., 7 = Friday (Jomeh)
    final leadingBlanks = firstDay.weekDay - 1;
    final today = DiaryDateKey.todayKey();

    final cells = <CalendarDayCell>[
      for (int i = 0; i < leadingBlanks; i++) const CalendarDayCell(),
    ];

    for (int day = 1; day <= totalDays; day++) {
      final key = DiaryDateKey.fromJalali(Jalali(jalaliYear, jalaliMonth, day));
      cells.add(CalendarDayCell(
        dateKey: key,
        displayDay: day,
        isToday: key == today,
      ));
    }

    return cells;
  }
}