import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'biorhythm.dart';
import 'local_files.dart';
import 'lunar_calendar.dart';
import 'profiles.dart';
import 'risk_report.dart';

const _lightRhythms = [Color(0xff9e3e2e), Color(0xff18654d), Color(0xff3e509b)];
const _darkRhythms = [Color(0xffffab96), Color(0xff93dfb6), Color(0xffb3c3ff)];

List<Color> _rhythmColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? _darkRhythms
    : _lightRhythms;

String _riskLabel(DayRhythm day) =>
    day.risks.entries.map((e) => '${e.key.label} ${e.value.label}').join(' · ');

String reminderLabel(Reminder reminder) {
  final date = reminder.day.date;
  return '${date.month}월 ${date.day}일 ${reminder.profile.name} · ${_riskLabel(reminder.day)}';
}

Future<DateTime?> _pickDate(BuildContext context, DateTime date) async {
  final first = DateTime(1000);
  final last = DateTime(9999, 12, 31);
  final picked = await showDatePicker(
    context: context,
    initialDate: date,
    firstDate: first,
    lastDate: last,
  );
  return picked == null ? null : dayDate(dayNumber(picked));
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          ...children,
        ],
      ),
    ),
  );
}

class _DaySummary extends StatelessWidget {
  const _DaySummary(this.day);
  final DayRhythm day;

  @override
  Widget build(BuildContext context) {
    final lunar = LunarDate.fromSolar(day.date);
    final colors = _rhythmColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          longDate(day.date),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (lunar != null) Text(lunar.label),
        if (day.age < 0)
          const Text('태어나기 전 날짜예요.')
        else ...[
          Text(day.age == 0 ? '출생일' : '출생 후 ${day.age}일'),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final rhythm in Rhythm.values)
                Chip(
                  label: Text(
                    '${rhythm.label} ${day.percent(rhythm)}%',
                    style: TextStyle(
                      color: colors[rhythm.index],
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (day.risks.isNotEmpty)
            Text('${day.overlap ? '위험일 겹침 · ' : ''}${_riskLabel(day)}'),
        ],
      ],
    );
  }
}

class TodayView extends StatefulWidget {
  const TodayView({
    super.key,
    required this.profile,
    required this.today,
    required this.reminders,
  });
  final Profile profile;
  final DateTime today;
  final List<Reminder> reminders;

  @override
  State<TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends State<TodayView> {
  late DateTime _selected = widget.today;
  int _months = 1;

  @override
  void didUpdateWidget(TodayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected == oldWidget.today) _selected = widget.today;
  }

  @override
  Widget build(BuildContext context) {
    final birth = widget.profile.solarBirth!;
    final selectedDay = dayNumber(_selected);
    final start = monthStart(_selected, -((_months - 1) ~/ 2));
    final end = monthStart(start, _months).subtract(const Duration(days: 1));
    final first = dayNumber(start);
    final days = dayNumber(end) - first;
    final colors = _rhythmColors(context);
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      primary: false,
      padding: const EdgeInsets.all(16),
      children: [
        _Panel(
          title: '오늘의 리듬',
          children: [_DaySummary(rhythmOn(birth, widget.today))],
        ),
        if (widget.reminders.isNotEmpty)
          _Panel(
            title: '다가오는 위험일 ${widget.reminders.length}건',
            children: [
              for (final item in widget.reminders.take(6))
                Text(reminderLabel(item)),
            ],
          ),
        _Panel(
          title: '바이오리듬 그래프',
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final months in [1, 3, 6])
                  ChoiceChip(
                    label: Text('$months개월'),
                    selected: _months == months,
                    onSelected: (_) => setState(() => _months = months),
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(isoDate(start))),
                Flexible(child: Text(isoDate(end))),
              ],
            ),
            SizedBox(
              height: 152,
              child: LayoutBuilder(
                builder: (context, constraints) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (tap) {
                    final offset =
                        (tap.localPosition.dx / constraints.maxWidth * days)
                            .round();
                    setState(
                      () => _selected = dayDate(first + offset.clamp(0, days)),
                    );
                  },
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 152),
                    painter: _RhythmChart(
                      age: first - dayNumber(birth),
                      days: days,
                      selected: selectedDay - first,
                      colors: colors,
                      grid: scheme.outlineVariant,
                      line: scheme.outline,
                    ),
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 16,
              children: [
                for (final rhythm in Rhythm.values)
                  Text(
                    '${rhythm.label} ${rhythm.period}일',
                    style: TextStyle(color: colors[rhythm.index]),
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: '이전 날',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () =>
                      setState(() => _selected = dayDate(selectedDay - 1)),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final date = await _pickDate(context, _selected);
                    if (date != null && mounted) {
                      setState(() => _selected = date);
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: const Text('날짜 선택'),
                ),
                IconButton(
                  tooltip: '다음 날',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () =>
                      setState(() => _selected = dayDate(selectedDay + 1)),
                ),
                TextButton(
                  onPressed: () => setState(() => _selected = widget.today),
                  child: const Text('오늘'),
                ),
              ],
            ),
            _DaySummary(rhythmOn(birth, _selected)),
          ],
        ),
      ],
    );
  }
}

class _RhythmChart extends CustomPainter {
  const _RhythmChart({
    required this.age,
    required this.days,
    required this.selected,
    required this.colors,
    required this.grid,
    required this.line,
  });

  final int age;
  final int days;
  final int selected;
  final List<Color> colors;
  final Color grid;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 6.0;
    final mid = size.height / 2;
    final height = mid - top;
    for (final value in [-1, -.5, 0, .5, 1]) {
      final y = mid - value * height;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()..color = value == 0 ? line : grid,
      );
    }
    final marker = size.width * selected / days;
    canvas.drawLine(
      Offset(marker, 0),
      Offset(marker, size.height),
      Paint()..color = line,
    );
    if (age + days < 0) return;
    final start = math.max(0, -age);
    for (final rhythm in Rhythm.values) {
      final path = Path()
        ..moveTo(
          size.width * start / days,
          mid - rhythm.value(age + start) * height,
        );
      for (var i = start + .5; i <= days; i += .5) {
        path.lineTo(
          size.width * i / days,
          mid - rhythm.value(age + i) * height,
        );
      }
      final color = colors[rhythm.index];
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
      if (selected + age >= 0) {
        canvas.drawCircle(
          Offset(marker, mid - rhythm.value(age + selected) * height),
          4,
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RhythmChart old) =>
      old.age != age ||
      old.days != days ||
      old.selected != selected ||
      old.colors != colors ||
      old.grid != grid;
}

class CalendarView extends StatefulWidget {
  const CalendarView({super.key, required this.profile, required this.today});
  final Profile profile;
  final DateTime today;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  late DateTime _selected = widget.today;
  late DateTime _month = monthStart(widget.today);

  void _move(int months) => setState(() {
    _month = monthStart(_month, months);
    final last = monthStart(_month, 1).subtract(const Duration(days: 1)).day;
    _selected = DateTime.utc(
      _month.year,
      _month.month,
      math.min(_selected.day, last),
    );
  });

  @override
  Widget build(BuildContext context) {
    final birth = widget.profile.solarBirth!;
    final first = dayNumber(_month);
    final length = dayNumber(monthStart(_month, 1)) - first;
    final leading = _month.weekday % 7;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      primary: false,
      padding: const EdgeInsets.all(16),
      children: [
        _Panel(
          title: '${_month.year}년 ${_month.month}월',
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: '이전 달',
                  onPressed: () => _move(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: '다음 달',
                  onPressed: () => _move(1),
                  icon: const Icon(Icons.chevron_right),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _month = monthStart(widget.today);
                    _selected = widget.today;
                  }),
                  child: const Text('오늘'),
                ),
              ],
            ),
            Table(
              children: [
                TableRow(
                  children: [
                    for (final weekday in ['일', '월', '화', '수', '목', '금', '토'])
                      Center(child: Text(weekday)),
                  ],
                ),
                for (var week = 0; week < (leading + length + 6) ~/ 7; week++)
                  TableRow(
                    children: [
                      for (var col = 0; col < 7; col++)
                        if (week * 7 + col >= leading &&
                            week * 7 + col < length + leading)
                          _dayCell(
                            context,
                            rhythmOn(
                              birth,
                              dayDate(first + week * 7 + col - leading),
                            ),
                          )
                        else
                          const SizedBox(height: 46),
                    ],
                  ),
              ],
            ),
            Wrap(
              spacing: 12,
              children: [
                Text('● 큰 위험', style: TextStyle(color: scheme.error)),
                Text('● 작은 위험', style: TextStyle(color: scheme.primary)),
                Text('● 겹침', style: TextStyle(color: scheme.tertiary)),
              ],
            ),
          ],
        ),
        _Panel(
          title: '선택한 날짜',
          children: [_DaySummary(rhythmOn(birth, _selected))],
        ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DayRhythm day) {
    final scheme = Theme.of(context).colorScheme;
    final selected = day.date == _selected;
    final riskColor = day.overlap
        ? scheme.tertiary
        : day.risks.containsValue(RiskKind.big)
        ? scheme.error
        : scheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: '${longDate(day.date)} ${_riskLabel(day)}',
      excludeSemantics: true,
      onTap: () => setState(() => _selected = day.date),
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _selected = day.date),
          child: SizedBox(
            height: 46,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${day.date.day}',
                  style: TextStyle(
                    fontWeight: day.date == widget.today
                        ? FontWeight.bold
                        : null,
                  ),
                ),
                if (day.risks.isNotEmpty)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: riskColor,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox(width: 5, height: 5),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RiskView extends StatefulWidget {
  const RiskView({super.key, required this.profile, required this.today});
  final Profile profile;
  final DateTime today;

  @override
  State<RiskView> createState() => _RiskViewState();
}

class _RiskViewState extends State<RiskView> {
  late DateTime _month = monthStart(widget.today);
  int _months = 3;
  RiskFilter _filter = RiskFilter.all;

  @override
  Widget build(BuildContext context) {
    final end = monthStart(_month, _months).subtract(const Duration(days: 1));
    final rows = riskDays(
      widget.profile.solarBirth!,
      _month,
      end,
      _filter,
    ).toList();
    final counts = RiskCounts(rows);
    final report = RiskReport(widget.profile, rows);
    final name = '데이리듬_${isoDate(_month)}';
    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.all(16),
      itemCount: rows.length + 1,
      itemBuilder: (context, i) {
        if (i != 0) {
          final day = rows[i - 1];
          return Card(
            child: ListTile(
              title: Text(longDate(day.date)),
              subtitle: Text(_riskLabel(day)),
            ),
          );
        }
        return _Panel(
          title: '위험일 목록',
          children: [
            const Text('위험일은 리듬 값이 0을 지나는 날이에요.'),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () async {
                    final date = await _pickDate(context, _month);
                    if (date != null && mounted) {
                      setState(() => _month = monthStart(date));
                    }
                  },
                  child: Text('시작 ${_month.year}년 ${_month.month}월'),
                ),
                DropdownButton<int>(
                  value: _months,
                  items: [
                    for (final n in [1, 3, 6, 12])
                      DropdownMenuItem(value: n, child: Text('$n개월')),
                  ],
                  onChanged: (n) => setState(() => _months = n!),
                ),
                DropdownButton<RiskFilter>(
                  value: _filter,
                  items: [
                    for (final filter in RiskFilter.values)
                      DropdownMenuItem(
                        value: filter,
                        child: Text(filter.label),
                      ),
                  ],
                  onChanged: (filter) => setState(() => _filter = filter!),
                ),
              ],
            ),
            Text(
              '위험일 ${counts.total}일 · 큰 ${counts.big}건 · 작은 ${counts.small}건 · 겹침 ${counts.overlaps}일',
            ),
            if (rows.isEmpty)
              const Text('이 기간에는 조건에 맞는 위험일이 없어요.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: () => saveTextFile(
                      context,
                      '$name.ics',
                      report.calendar,
                      'text/calendar',
                    ),
                    child: const Text('캘린더 .ics'),
                  ),
                  OutlinedButton(
                    onPressed: () => saveTextFile(
                      context,
                      '$name.csv',
                      report.csv,
                      'text/csv',
                    ),
                    child: const Text('표 .csv'),
                  ),
                  OutlinedButton(
                    onPressed: () => saveTextFile(
                      context,
                      '$name.json',
                      report.json,
                      'application/json',
                    ),
                    child: const Text('데이터 .json'),
                  ),
                  TextButton(
                    onPressed: () => copyText(context, report.plainTable),
                    child: const Text('표 복사'),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class StatsView extends StatefulWidget {
  const StatsView({super.key, required this.profile, required this.today});
  final Profile profile;
  final DateTime today;

  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView> {
  late int _year = widget.today.year;

  @override
  Widget build(BuildContext context) {
    final birth = widget.profile.solarBirth!;
    final monthly = [
      for (var m = 1; m <= 12; m++)
        RiskCounts(
          riskDays(
            birth,
            DateTime.utc(_year, m),
            DateTime.utc(_year, m + 1, 0),
          ),
        ),
    ];
    RiskCounts yearly(int year) => RiskCounts(
      riskDays(birth, DateTime.utc(year), DateTime.utc(year, 12, 31)),
    );
    final total = yearly(_year);
    return ListView(
      primary: false,
      padding: const EdgeInsets.all(16),
      children: [
        _Panel(
          title: '$_year년 위험일 통계',
          children: [
            Wrap(
              children: [
                IconButton(
                  tooltip: '이전 해',
                  onPressed: () => setState(() => _year--),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: '다음 해',
                  onPressed: () => setState(() => _year++),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Text(
              '위험일 ${total.total}일 · 큰 ${total.big}건 · 작은 ${total.small}건 · 겹침 ${total.overlaps}일',
            ),
            _MonthlyBars(monthly),
          ],
        ),
        _Panel(
          title: '월별 상세',
          children: [
            _table(
              ['월', '위험일', '큰', '작은', '겹침', '신체', '감성', '지성'],
              [
                for (var i = 0; i < monthly.length; i++)
                  [
                    '${i + 1}월',
                    monthly[i].total,
                    monthly[i].big,
                    monthly[i].small,
                    monthly[i].overlaps,
                    ...monthly[i].byRhythm,
                  ],
                [
                  '합계',
                  total.total,
                  total.big,
                  total.small,
                  total.overlaps,
                  ...total.byRhythm,
                ],
              ],
            ),
          ],
        ),
        _Panel(
          title: '연도별 비교',
          children: [
            _table(
              ['연도', '위험일', '큰', '작은', '겹침', '3중'],
              [
                for (var y = _year - 2; y <= _year + 2; y++)
                  _yearRow(y, yearly(y)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  List<Object> _yearRow(int year, RiskCounts counts) => [
    year,
    counts.total,
    counts.big,
    counts.small,
    counts.overlaps,
    counts.triples,
  ];

  Widget _table(List<String> columns, List<List<Object>> rows) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          horizontalMargin: 8,
          columnSpacing: 18,
          columns: [
            for (var i = 0; i < columns.length; i++)
              DataColumn(label: Text(columns[i]), numeric: i != 0),
          ],
          rows: [
            for (final row in rows)
              DataRow(cells: [for (final item in row) DataCell(Text('$item'))]),
          ],
        ),
      );
}

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars(this.monthly);
  final List<RiskCounts> monthly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = monthly.fold(
      1,
      (m, c) => math.max(m, math.max(c.big, math.max(c.small, c.overlaps))),
    );
    Widget bar(int value, Color color) => Flexible(
      child: Container(height: 90 * value / max, color: color),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < monthly.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 90,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              bar(monthly[i].big, scheme.error),
                              bar(monthly[i].small, scheme.primary),
                              bar(monthly[i].overlaps, scheme.tertiary),
                            ],
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${i + 1}'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 12,
          children: [
            Text('● 큰 위험', style: TextStyle(color: scheme.error)),
            Text('● 작은 위험', style: TextStyle(color: scheme.primary)),
            Text('● 겹침', style: TextStyle(color: scheme.tertiary)),
          ],
        ),
      ],
    );
  }
}
