import 'dart:math' as math;

const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
const _millisecondsPerDay = Duration.millisecondsPerDay;

int dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    _millisecondsPerDay;

DateTime dayDate(int number) => DateTime.fromMillisecondsSinceEpoch(
  number * _millisecondsPerDay,
  isUtc: true,
);

DateTime todayDate() => dayDate(dayNumber(DateTime.now()));

String twoDigits(int value) => value.toString().padLeft(2, '0');
String isoDate(DateTime date) =>
    '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';
String longDate(DateTime date) =>
    '${date.year}년 ${date.month}월 ${date.day}일 ${weekdays[date.weekday - 1]}요일';

DateTime monthStart(DateTime date, [int offset = 0]) =>
    DateTime.utc(date.year, date.month + offset);

enum Rhythm {
  physical('phy', '신체', 21),
  emotional('emo', '감성', 28),
  intellectual('int', '지성', 33);

  const Rhythm(this.key, this.label, this.period);

  final String key;
  final String label;
  final int period;

  double value(num age) => math.sin(2 * math.pi * age / period);

  RiskKind? risk(int age) {
    if (age <= 0) return null;
    final crossing = (2 * age + period - 1) ~/ period;
    if (crossing * period >= 2 * (age + 1)) return null;
    return crossing.isEven ? RiskKind.big : RiskKind.small;
  }
}

enum RiskKind {
  big('큰 위험일', 'big'),
  small('작은 위험일', 'small');

  const RiskKind(this.label, this.key);

  final String label;
  final String key;
}

enum RiskFilter {
  all('전체', 'all'),
  big('큰 위험일만', 'big'),
  overlap('겹치는 날만', 'ovl');

  const RiskFilter(this.label, this.key);

  final String label;
  final String key;

  bool matches(DayRhythm day) => switch (this) {
    all => day.risks.isNotEmpty,
    big => day.risks.containsValue(RiskKind.big),
    overlap => day.overlap,
  };

  static RiskFilter fromKey(Object? key) =>
      values.firstWhere((filter) => filter.key == key, orElse: () => all);
}

class DayRhythm {
  DayRhythm(this.date, this.age);

  final DateTime date;
  final int age;
  late final Map<Rhythm, RiskKind> risks = {
    for (final rhythm in Rhythm.values) rhythm: ?rhythm.risk(age),
  };

  bool get overlap => risks.length > 1;

  int? percent(Rhythm rhythm) =>
      age < 0 ? null : (100 * rhythm.value(age) + .5).floor();
}

DayRhythm rhythmOn(DateTime birth, DateTime date) =>
    DayRhythm(date, dayNumber(date) - dayNumber(birth));

Iterable<DayRhythm> riskDays(
  DateTime birth,
  DateTime start,
  DateTime end, [
  RiskFilter filter = RiskFilter.all,
]) sync* {
  final born = dayNumber(birth);
  final last = dayNumber(end);
  for (var day = math.max(dayNumber(start), born + 1); day <= last; day++) {
    final rhythm = DayRhythm(dayDate(day), day - born);
    if (filter.matches(rhythm)) yield rhythm;
  }
}

class RiskCounts {
  RiskCounts(Iterable<DayRhythm> days) {
    for (final day in days) {
      total++;
      if (day.overlap) overlaps++;
      if (day.risks.length == 3) triples++;
      for (final entry in day.risks.entries) {
        byRhythm[entry.key.index]++;
        switch (entry.value) {
          case RiskKind.big:
            big++;
          case RiskKind.small:
            small++;
        }
      }
    }
  }

  int total = 0;
  int big = 0;
  int small = 0;
  int overlaps = 0;
  int triples = 0;
  final byRhythm = List<int>.filled(Rhythm.values.length, 0);
}
