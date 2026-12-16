import 'dart:math';

/// A local calendar interval, including payday and excluding the next one.
/// The temporary payday replaces one regular boundary, even after it passes.
class PayCycle {
  final DateTime start, end, previous;
  const PayCycle(this.previous, this.start, this.end);

  static DateTime dayInMonth(int year, int month, int day) =>
      DateTime(year, month, min(day, DateTime(year, month + 1, 0).day));

  factory PayCycle.at(
    DateTime now,
    int day, {
    DateTime? replaced,
    DateTime? replacement,
  }) {
    final dates = <DateTime>[];
    for (var i = -4; i <= 3; i++) {
      final date = dayInMonth(now.year, now.month + i, day);
      dates.add(date == replaced && replacement != null ? replacement : date);
    }
    dates.sort();
    final next = dates.indexWhere((d) => d.isAfter(now));
    return PayCycle(dates[next - 2], dates[next - 1], dates[next]);
  }

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);

  List<DateTime> dueDates(int day) {
    final dates = <DateTime>[];
    for (var m = start.month; ; m++) {
      final d = dayInMonth(start.year, m, day);
      if (!d.isBefore(end)) break;
      if (contains(d)) dates.add(d);
    }
    return dates;
  }
}
