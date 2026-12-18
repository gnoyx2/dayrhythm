import 'dart:async';
import 'dart:io';

import 'package:dayrhythm/main.dart';
import 'package:dayrhythm/profiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store extends ProfileStore {
  _Store() : super(Directory.systemTemp);

  CalendarData snapshot = const CalendarData();

  @override
  Future<CalendarData> read() async => snapshot;

  @override
  Future<void> write(CalendarData data) async => snapshot = data;
}

void main() {
  testWidgets('프로필 정보를 읽는 동안 로딩 화면을 표시한다', (tester) async {
    final pending = Completer<ProfileStore>();
    await tester.pumpWidget(
      DayRhythmApp(openStore: () => pending.future),
    );
    expect(find.text('데이리듬'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    pending.complete(_Store());
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('프로필을 등록한 뒤 달력과 위험일을 확인한다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _Store();
    await tester.pumpWidget(DayRhythmApp(openStore: () async => store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 생년월일 등록'));
    await tester.pumpAndSettle();
    for (final field in {
      '이름 또는 별명': '테스트 프로필',
      '태어난 해': '1985',
      '월': '5',
      '일': '1',
    }.entries) {
      await tester.enterText(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == field.key,
        ),
        field.value,
      );
    }
    await tester.tap(find.text('저장하고 리듬 보기'));
    await tester.pumpAndSettle();
    expect(store.snapshot.active?.name, '테스트 프로필');
    expect(find.text('오늘의 리듬'), findsOneWidget);
    await tester.tap(find.text('달력'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('다음 달'), findsOneWidget);
    await tester.tap(find.text('위험일'));
    await tester.pumpAndSettle();
    expect(find.text('위험일 목록'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
