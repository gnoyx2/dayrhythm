import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'biorhythm.dart';
import 'local_files.dart';
import 'profiles.dart';
import 'profiles_view.dart';
import 'rhythm_views.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(
      'assets/LICENSE.korean-lunar-calendar.txt',
    );
    yield LicenseEntryWithLineBreaks(['korean-lunar-calendar'], text);
  });
  runApp(const DayRhythmApp());
}

class DayRhythmApp extends StatelessWidget {
  const DayRhythmApp({super.key, this.openStore = ProfileStore.open});

  final Future<ProfileStore> Function() openStore;

  ThemeData _theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xff195f48),
      brightness: brightness,
    );
    return ThemeData(colorScheme: colors, brightness: brightness);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '데이리듬',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    locale: const Locale('ko'),
    supportedLocales: const [Locale('ko')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _Home(openStore: openStore),
  );
}

class _Home extends StatefulWidget {
  const _Home({required this.openStore});

  final Future<ProfileStore> Function() openStore;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late final AppLifecycleListener _lifecycle;
  late ProfileStore _store;
  CalendarData? _data;
  var _today = todayDate();
  var _tab = 0;
  var _loadFailed = false;
  var _saving = false;
  var _notifying = false;
  final _notifications = FlutterLocalNotificationsPlugin();
  static const _watch = MethodChannel('dayrhythm/watch');
  Future<bool?>? _notificationInit;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final today = todayDate();
        if (_today != today) setState(() => _today = today);
        unawaited(_notifyUpcoming());
      },
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _store = await widget.openStore();
      final data = await _store.read();
      if (!mounted) return;
      setState(() => _data = data);
      unawaited(_syncWatch(data));
      unawaited(_notifyUpcoming());
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<bool> _save(CalendarData data) async {
    if (_saving) return false;
    setState(() => _saving = true);
    try {
      await _store.write(data);
      if (mounted) setState(() => _data = data);
      unawaited(_syncWatch(data));
      return true;
    } on Exception {
      if (mounted) message(context, '저장하지 못했어요. 다시 시도해 주세요.');
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _syncWatch(CalendarData data) async {
    final profile = data.active;
    try {
      await _watch.invokeMethod<void>(
        'sync',
        jsonEncode({
          if (profile != null) 'name': profile.name,
          if (profile != null) 'birthDay': dayNumber(profile.solarBirth!),
        }),
      );
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  Future<void> _edit(Profile? existing) async {
    final profile = await showDialog<Profile>(
      context: context,
      builder: (_) => ProfileDialog(profile: existing),
    );
    if (!mounted || profile == null) return;
    final data = _data!;
    final profiles = [
      for (final item in data.profiles) item.id == profile.id ? profile : item,
      if (existing == null) profile,
    ];
    if (await _save(data.copyWith(profiles: profiles, activeId: profile.id)) &&
        mounted) {
      if (existing == null) setState(() => _tab = 0);
      message(context, '${profile.name} 프로필을 저장했어요.');
    }
  }

  Future<bool?> _initializeNotifications() =>
      _notificationInit ??= _notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );

  Future<void> _setDeviceAlerts(bool enabled) async {
    if (enabled) {
      try {
        await _initializeNotifications();
        final granted = Platform.isIOS
            ? await _notifications
                  .resolvePlatformSpecificImplementation<
                    IOSFlutterLocalNotificationsPlugin
                  >()
                  ?.requestPermissions(alert: true, badge: false, sound: true)
            : await _notifications
                  .resolvePlatformSpecificImplementation<
                    AndroidFlutterLocalNotificationsPlugin
                  >()
                  ?.requestNotificationsPermission();
        if (!mounted) return;
        if (granted != true) {
          message(context, '기기 설정에서 알림 권한을 허용해 주세요.');
          return;
        }
      } on Exception {
        _notificationInit = null;
        if (mounted) message(context, '기기 알림을 켤 수 없어요.');
        return;
      }
    }
    if (!mounted) return;
    final data = _data!;
    if (await _save(
          data.copyWith(alerts: data.alerts.copyWith(device: enabled)),
        ) &&
        enabled) {
      unawaited(_notifyUpcoming(force: true));
    }
  }

  Future<void> _notifyUpcoming({bool force = false}) async {
    final data = _data;
    if (data == null || !data.alerts.device || _notifying) return;
    final upcoming = data.reminders(_today);
    if (upcoming.isEmpty) return;
    _notifying = true;
    try {
      final last = _store.lastNotification;
      final stamp = isoDate(_today);
      if (!force && await last.exists() && await last.readAsString() == stamp) {
        return;
      }
      await _initializeNotifications();
      final allowed = Platform.isIOS
          ? (await _notifications
                    .resolvePlatformSpecificImplementation<
                      IOSFlutterLocalNotificationsPlugin
                    >()
                    ?.checkPermissions())
                ?.isEnabled
          : await _notifications
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.areNotificationsEnabled();
      if (allowed != true ||
          _data?.alerts.device != true ||
          _data?.alerts.enabled != true) {
        return;
      }
      await _notifications.show(
        1,
        '데이리듬 위험일 알림',
        upcoming.take(4).map(reminderLabel).join('\n'),
        const NotificationDetails(
          android: AndroidNotificationDetails('risk_days', '위험일 알림'),
          iOS: DarwinNotificationDetails(),
        ),
      );
      await last.writeAsString(stamp);
    } on Exception {
      _notificationInit = null;
      if (force && mounted) message(context, '위험일 알림을 보낼 수 없어요.');
    } finally {
      _notifying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xff121e1a)
            : const Color(0xfff1f7f3),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/icon.png',
                      width: 96,
                      height: 96,
                      cacheWidth: (96 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '데이리듬',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  if (_loadFailed) ...[
                    const Text(
                      '저장된 자료를 읽을 수 없어요.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        setState(() => _loadFailed = false);
                        unawaited(_load());
                      },
                      child: const Text('다시 시도'),
                    ),
                  ] else
                    const SizedBox(
                      width: 72,
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                        semanticsLabel: '프로필 정보 불러오는 중',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final profile = data.active;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon.png',
                width: 32,
                height: 32,
                cacheWidth: (32 * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(child: Text('데이리듬')),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: IgnorePointer(
              ignoring: _saving,
              child: Column(
                children: [
                  if (profile != null && _tab != 4)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: '보고 있는 프로필',
                          border: OutlineInputBorder(),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isDense: true,
                            isExpanded: true,
                            value: profile.id,
                            items: [
                              for (final member in data.profiles)
                                DropdownMenuItem(
                                  value: member.id,
                                  child: Text(
                                    member.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (id) =>
                                _save(data.copyWith(activeId: id)),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: IndexedStack(
                      index: _tab,
                      children: [
                        for (var page = 0; page < 4; page++)
                          if (profile == null)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '등록된 프로필이 없어요',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                      onPressed: () => _edit(null),
                                      icon: const Icon(Icons.person_add_alt),
                                      label: const Text('내 생년월일 등록'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            switch (page) {
                              0 => TodayView(
                                profile: profile,
                                today: _today,
                                reminders: data.reminders(_today),
                              ),
                              1 => CalendarView(
                                profile: profile,
                                today: _today,
                              ),
                              2 => RiskView(profile: profile, today: _today),
                              _ => StatsView(profile: profile, today: _today),
                            },
                        ProfilesView(
                          data: data,
                          today: _today,
                          onEdit: _edit,
                          onSave: _save,
                          onDeviceAlerts: _setDeviceAlerts,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.show_chart), label: '오늘'),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: '달력',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            label: '위험일',
          ),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: '통계'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: '프로필'),
        ],
      ),
    );
  }
}
