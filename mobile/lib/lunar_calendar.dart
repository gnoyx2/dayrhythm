import 'biorhythm.dart';

part 'lunar_year_data.dart';

const _firstYear = 1000;
const _lastYear = 2050;
final _yearStarts = _makeYearStarts();
final _lastSolarDay = dayNumber(DateTime.utc(_lastYear, 12, 31));

List<int> _makeYearStarts() {
  final starts = [dayNumber(DateTime.utc(_firstYear, 2, 13))];
  for (final year in _lunarYears) {
    starts.add(starts.last + ((year >> 17) & 511));
  }
  return starts;
}

class LunarDate {
  const LunarDate(this.year, this.month, this.day, this.leap);

  final int year;
  final int month;
  final int day;
  final bool leap;

  String get label =>
      '음력 $year.${twoDigits(month)}.${twoDigits(day)}${leap ? ' (윤달)' : ''}';

  static int leapMonth(int year) => year < _firstYear || year > _lastYear
      ? 0
      : (_lunarYears[year - _firstYear] >> 12) & 15;

  static int monthLength(int year, int month, bool leap) {
    if (year < _firstYear || year > _lastYear || month < 1 || month > 12) {
      return 0;
    }
    if (leap && leapMonth(year) != month) return 0;
    final data = _lunarYears[year - _firstYear];
    final length = 29 + ((data >> (leap ? 16 : 12 - month)) & 1);
    if (year == _lastYear) {
      if (month == 11) return 18;
      if (month == 12) return 0;
    }
    return length;
  }

  DateTime? toSolar() {
    if (day < 1 || day > monthLength(year, month, leap)) return null;
    var offset = day - 1;
    final intercalary = leapMonth(year);
    for (var m = 1; m < month; m++) {
      offset += monthLength(year, m, false);
      if (m == intercalary) offset += monthLength(year, m, true);
    }
    if (leap) offset += monthLength(year, month, false);
    return dayDate(_yearStarts[year - _firstYear] + offset);
  }

  static LunarDate? fromSolar(DateTime date) {
    final day = dayNumber(date);
    if (day < _yearStarts.first || day > _lastSolarDay) return null;
    var year = date.year;
    if (day < _yearStarts[year - _firstYear]) year--;
    var remaining = day - _yearStarts[year - _firstYear];
    final intercalary = leapMonth(year);
    for (var month = 1; month <= 12; month++) {
      final length = monthLength(year, month, false);
      if (remaining < length) {
        return LunarDate(year, month, remaining + 1, false);
      }
      remaining -= length;
      if (month == intercalary) {
        final leapLength = monthLength(year, month, true);
        if (remaining < leapLength) {
          return LunarDate(year, month, remaining + 1, true);
        }
        remaining -= leapLength;
      }
    }
    return null;
  }
}
