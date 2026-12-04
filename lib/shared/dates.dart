/// Local calendar-date helpers. Reports group by the transaction's local date
/// (`YYYY-MM-DD`), so ranges are expressed as half-open date-string pairs.
abstract final class Dates {
  static String key(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}-${_two(value.day)}';

  static DateTime parse(String key) {
    final parts = key.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime monthStart(DateTime value) =>
      DateTime(value.year, value.month);

  static DateTime addMonths(DateTime month, int delta) =>
      DateTime(month.year, month.month + delta);

  static int daysInMonth(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;

  /// Start of the week containing [value]; [weekStart] is 1 (Mon)…7 (Sun).
  static DateTime weekStart(DateTime value, {int weekStart = 1}) {
    final day = dateOnly(value);
    final offset = (day.weekday - weekStart) % 7;
    return DateTime(day.year, day.month, day.day - offset);
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// A half-open local date range `[start, end)`.
class DateRange {
  const DateRange(this.start, this.end);

  factory DateRange.month(DateTime month) {
    final start = Dates.monthStart(month);
    return DateRange(start, Dates.addMonths(start, 1));
  }

  factory DateRange.year(int year) =>
      DateRange(DateTime(year), DateTime(year + 1));

  factory DateRange.week(DateTime anyDay, {int weekStart = 1}) {
    final start = Dates.weekStart(anyDay, weekStart: weekStart);
    return DateRange(start, DateTime(start.year, start.month, start.day + 7));
  }

  final DateTime start;
  final DateTime end;

  String get fromKey => Dates.key(start);
  String get toKey => Dates.key(end);

  int get days => DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

  bool contains(DateTime day) =>
      !Dates.dateOnly(day).isBefore(start) && Dates.dateOnly(day).isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}
