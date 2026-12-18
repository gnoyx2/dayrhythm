import 'dart:convert';

import 'biorhythm.dart';
import 'lunar_calendar.dart';
import 'profiles.dart';

class RiskReport {
  const RiskReport(this.profile, this.days);

  final Profile profile;
  final List<DayRhythm> days;

  Iterable<List<Object>> _table() sync* {
    yield [
      '이름',
      '날짜',
      '요일',
      '음력',
      '출생후일수',
      '신체',
      '감성',
      '지성',
      '위험리듬',
      '구분',
      '겹침',
    ];
    for (final day in days) {
      yield [
        profile.name,
        isoDate(day.date),
        weekdays[day.date.weekday - 1],
        LunarDate.fromSolar(day.date)?.label ?? '',
        day.age,
        for (final rhythm in Rhythm.values) '${day.percent(rhythm)}%',
        day.risks.keys.map((rhythm) => rhythm.label).join('/'),
        day.risks.values.map((kind) => kind.label).join('/'),
        if (day.overlap) '${day.risks.length}중' else '',
      ];
    }
  }

  String get csv =>
      '\uFEFF${_table().map((row) => row.map(_csvCell).join(',')).join('\r\n')}';
  String get plainTable => _table().map((row) => row.join('\t')).join('\n');

  String get json => const JsonEncoder.withIndent('  ').convert({
    'profile': {
      'name': profile.name,
      'memo': profile.memo,
      'input': profile.birthLabel,
      'solarBirth': isoDate(profile.solarBirth!),
    },
    'periods': {for (final rhythm in Rhythm.values) rhythm.key: rhythm.period},
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'days': [
      for (final day in days)
        {
          'date': isoDate(day.date),
          'dayIndex': day.age,
          'values': {
            for (final rhythm in Rhythm.values) rhythm.key: day.percent(rhythm),
          },
          'critical': [
            for (final e in day.risks.entries)
              {'rhythm': e.key.label, 'type': e.value.label},
          ],
          'overlap': day.overlap,
        },
    ],
  });

  String get calendar {
    final now = DateTime.now().toUtc().toIso8601String();
    final stamp = '${now.split('.').first.replaceAll(RegExp('[-:]'), '')}Z';
    final id = base64Url.encode(utf8.encode(profile.id)).replaceAll('=', '');
    final lines = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//gnoyx2//DayRhythm//KO',
      'CALSCALE:GREGORIAN',
      'X-WR-CALNAME:${_calendarText('데이리듬 - ${profile.name}')}',
    ];
    for (final day in days) {
      final date = isoDate(day.date).replaceAll('-', '');
      final next = isoDate(
        day.date.add(const Duration(days: 1)),
      ).replaceAll('-', '');
      final title = _calendarText(
        '${profile.name} ${day.risks.entries.map((e) => '${e.key.label} ${e.value.label}').join(' · ')}',
      );
      lines.addAll([
        'BEGIN:VEVENT',
        'UID:$id-$date@dayrhythm',
        'DTSTAMP:$stamp',
        'DTSTART;VALUE=DATE:$date',
        'DTEND;VALUE=DATE:$next',
        'SUMMARY:$title',
        'TRANSP:TRANSPARENT',
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        'DESCRIPTION:$title',
        'TRIGGER:-PT15H',
        'END:VALARM',
        'END:VEVENT',
      ]);
    }
    lines.add('END:VCALENDAR');
    return '${lines.map(_foldCalendarLine).join('\r\n')}\r\n';
  }
}

String _csvCell(Object value) {
  var text = value.toString();
  if (value is String && RegExp(r'^[=+\-@]').hasMatch(value.trimLeft())) {
    text = "'$text";
  }
  return '"${text.replaceAll('"', '""')}"';
}

String _calendarText(String text) => text
    .replaceAll('\\', '\\\\')
    .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n')
    .replaceAll(',', r'\,')
    .replaceAll(';', r'\;');

String _foldCalendarLine(String text) {
  final folded = StringBuffer();
  var bytes = 0;
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final width = utf8.encode(char).length;
    if (bytes + width > 75) {
      folded.write('\r\n ');
      bytes = 1;
    }
    folded.write(char);
    bytes += width;
  }
  return folded.toString();
}
