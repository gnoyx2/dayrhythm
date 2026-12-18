import 'dart:io';

import 'package:dayrhythm/biorhythm.dart';
import 'package:dayrhythm/lunar_calendar.dart';
import 'package:dayrhythm/profiles.dart';
import 'package:dayrhythm/risk_report.dart';
import 'package:flutter_test/flutter_test.dart';

const _webBackup = '''
{
  "app":"dayrhythm","version":1,
  "data":{
    "v":1,"activeId":"p1",
    "profiles":[{"id":"p1","name":"테스트 프로필","memo":"본인","cal":"lunar","leap":true,"y":2025,"m":6,"d":1}],
    "settings":{"notify":true,"lead":7,"ntype":"ovl","allProfiles":true}
  }
}
''';

void main() {
  test('음력 평달과 윤달이 기존 앱의 양력 날짜와 일치한다', () {
    expect(
      const LunarDate(1985, 3, 12, false).toSolar(),
      DateTime.utc(1985, 5, 1),
    );
    expect(
      const LunarDate(2024, 1, 1, false).toSolar(),
      DateTime.utc(2024, 2, 10),
    );
    expect(
      const LunarDate(2025, 6, 1, true).toSolar(),
      DateTime.utc(2025, 7, 25),
    );
    expect(const LunarDate(2025, 5, 1, true).toSolar(), isNull);
    final leap = LunarDate.fromSolar(DateTime.utc(2025, 7, 25))!;
    expect(leap.label, '음력 2025.06.01 (윤달)');
    expect(
      const LunarDate(2050, 11, 18, false).toSolar(),
      DateTime.utc(2050, 12, 31),
    );
    expect(LunarDate.fromSolar(DateTime.utc(2051)), isNull);
  });

  test('출생일과 반일 단위 0선 교차를 기존 주기로 판정한다', () {
    final birth = DateTime.utc(2000, 1, 1);
    expect(
      rhythmOn(birth, DateTime.utc(1999, 12, 31)).percent(Rhythm.physical),
      isNull,
    );
    expect(rhythmOn(birth, birth).risks, isEmpty);
    expect(Rhythm.physical.risk(10), RiskKind.small);
    expect(Rhythm.physical.risk(11), isNull);
    expect(Rhythm.physical.risk(21), RiskKind.big);
    final shared = birth.add(const Duration(days: 924));
    final days = riskDays(birth, shared, shared, RiskFilter.overlap).toList();
    expect(days.single.risks.length, 3);
    expect(RiskCounts(days).triples, 1);
  });

  test('웹 백업을 가져와 파일에 영속 저장하고 다시 내보낸다', () async {
    final folder = await Directory.systemTemp.createTemp(
      'dayrhythm-test',
    );
    addTearDown(() async => folder.delete(recursive: true));
    final store = ProfileStore(folder);
    expect((await store.read()).profiles, isEmpty);
    final backup = CalendarData.decode(_webBackup);
    expect(backup.active!.solarBirth, DateTime.utc(2025, 7, 25));
    expect(backup.alerts.filter, RiskFilter.overlap);
    final updated = backup.copyWith(alerts: backup.alerts.copyWith(lead: 3));
    await store.write(backup);
    await store.write(updated);
    final saved = await ProfileStore(folder).read();
    expect(saved.toJson(), updated.toJson());
    expect(CalendarData.decode(saved.backup()).toJson(), updated.toJson());
    expect(
      () => CalendarData.decode(_webBackup.replaceAll('"m":6', '"m":5')),
      throwsFormatException,
    );
  });

  test('한글과 겹친 위험일을 캘린더 및 표로 내보낸다', () {
    final profile = CalendarData.decode(_webBackup).active!;
    final born = profile.solarBirth!;
    final date = born.add(const Duration(days: 924));
    final report = RiskReport(profile, riskDays(born, date, date).toList());
    expect(report.calendar, contains('BEGIN:VEVENT\r\n'));
    expect(report.calendar, contains('PRODID:-//gnoyx2//DayRhythm//KO'));
    expect(report.calendar, contains('@dayrhythm'));
    expect(
      report.calendar,
      contains('DTSTART;VALUE=DATE:${isoDate(date).replaceAll('-', '')}'),
    );
    expect(report.csv, startsWith('\uFEFF"이름","날짜"'));
    expect(report.json, contains('"overlap": true'));
  });
}
