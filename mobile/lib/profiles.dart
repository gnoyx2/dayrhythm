import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import 'biorhythm.dart';
import 'lunar_calendar.dart';

String newProfileId() =>
    'p${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random.secure().nextInt(1 << 30).toRadixString(36)}';

String _limited(String text, int length) =>
    String.fromCharCodes(text.runes.take(length));

class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.memo,
    required this.year,
    required this.month,
    required this.day,
    this.lunar = false,
    this.leap = false,
    this.example = false,
  });

  final String id;
  final String name;
  final String memo;
  final int year;
  final int month;
  final int day;
  final bool lunar;
  final bool leap;
  final bool example;

  DateTime? get solarBirth {
    if (lunar) return LunarDate(year, month, day, leap).toSolar();
    if (year < 1000 || year > 9999 || month < 1 || month > 12 || day < 1) {
      return null;
    }
    final date = DateTime.utc(year, month, day);
    return date.month == month && date.day == day ? date : null;
  }

  String get birthLabel => lunar
      ? LunarDate(year, month, day, leap).label
      : '양력 $year.${twoDigits(month)}.${twoDigits(day)}';

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'memo': memo,
    'cal': lunar ? 'lunar' : 'solar',
    'leap': leap,
    'y': year,
    'm': month,
    'd': day,
    'example': example,
  };
}

class AlertSettings {
  const AlertSettings({
    this.enabled = true,
    this.lead = 3,
    this.filter = RiskFilter.all,
    this.allProfiles = false,
    this.device = false,
  });

  factory AlertSettings.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const AlertSettings();
    final lead = int.tryParse('${json['lead']}');
    return AlertSettings(
      enabled: json['notify'] != false,
      lead: (lead != null && leadOptions.contains(lead)) ? lead : 3,
      filter: RiskFilter.fromKey(json['ntype']),
      allProfiles: json['allProfiles'] == true,
      device: json['device'] == true,
    );
  }

  static const leadOptions = [1, 3, 7, 14];
  final bool enabled;
  final int lead;
  final RiskFilter filter;
  final bool allProfiles;
  final bool device;

  AlertSettings copyWith({
    bool? enabled,
    int? lead,
    RiskFilter? filter,
    bool? allProfiles,
    bool? device,
  }) => AlertSettings(
    enabled: enabled ?? this.enabled,
    lead: lead ?? this.lead,
    filter: filter ?? this.filter,
    allProfiles: allProfiles ?? this.allProfiles,
    device: device ?? this.device,
  );

  Map<String, Object?> toJson() => {
    'notify': enabled,
    'lead': lead,
    'ntype': filter.key,
    'allProfiles': allProfiles,
    'device': device,
  };
}

typedef Reminder = ({Profile profile, DayRhythm day});

class CalendarData {
  const CalendarData({
    this.profiles = const [],
    this.activeId,
    this.alerts = const AlertSettings(),
  });

  factory CalendarData.decode(String text) {
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final root = jsonDecode(text);
    if (root is! Map<String, dynamic>) throw const FormatException();
    final data = root.containsKey('data') ? root['data'] : root;
    if (data is! Map<String, dynamic> || data['profiles'] is! List) {
      throw const FormatException();
    }
    final ids = <String>{};
    final profiles = <Profile>[];
    for (final item in data['profiles'] as List) {
      if (item is! Map<String, dynamic> ||
          item['name'] is! String ||
          (item['cal'] != 'solar' && item['cal'] != 'lunar') ||
          item['y'] is! int ||
          item['m'] is! int ||
          item['d'] is! int) {
        throw const FormatException();
      }
      final originalId = item['id'];
      final id =
          originalId is String && originalId.isNotEmpty && ids.add(originalId)
          ? originalId
          : newProfileId();
      final profile = Profile(
        id: id,
        name: _limited(item['name'] as String, 20),
        memo: _limited((item['memo'] ?? item['rel'])?.toString() ?? '', 12),
        lunar: item['cal'] == 'lunar',
        leap: item['leap'] == true,
        year: item['y'] as int,
        month: item['m'] as int,
        day: item['d'] as int,
        example: item['example'] == true,
      );
      if (profile.solarBirth == null) throw const FormatException();
      profiles.add(profile);
    }
    return CalendarData(
      profiles: List.unmodifiable(profiles),
      activeId: data['activeId'] is String ? data['activeId'] as String : null,
      alerts: AlertSettings.fromJson(data['settings']),
    );
  }

  final List<Profile> profiles;
  final String? activeId;
  final AlertSettings alerts;

  Profile? get active {
    for (final profile in profiles) {
      if (profile.id == activeId) return profile;
    }
    return profiles.firstOrNull;
  }

  CalendarData copyWith({
    List<Profile>? profiles,
    String? activeId,
    AlertSettings? alerts,
  }) => CalendarData(
    profiles: profiles ?? this.profiles,
    activeId: activeId ?? this.activeId,
    alerts: alerts ?? this.alerts,
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'activeId': active?.id,
    'profiles': profiles.map((profile) => profile.toJson()).toList(),
    'settings': alerts.toJson(),
  };

  String backup() => const JsonEncoder.withIndent('  ').convert({
    'app': 'dayrhythm',
    'version': 1,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'data': toJson(),
  });

  List<Reminder> reminders(DateTime today) {
    if (!alerts.enabled) return [];
    final chosen = alerts.allProfiles ? profiles : [?active];
    final end = today.add(Duration(days: alerts.lead));
    return [
      for (final profile in chosen)
        if (!profile.example)
          for (final day in riskDays(
            profile.solarBirth!,
            today,
            end,
            alerts.filter,
          ))
            (profile: profile, day: day),
    ]..sort((a, b) => a.day.date.compareTo(b.day.date));
  }
}

class ProfileStore {
  ProfileStore(Directory directory)
    : file = File('${directory.path}/dayrhythm.json'),
      lastNotification = File('${directory.path}/last-notification');

  static Future<ProfileStore> open() async =>
      ProfileStore(await getApplicationSupportDirectory());

  final File file;
  final File lastNotification;

  Future<CalendarData> read() async => await file.exists()
      ? CalendarData.decode(await file.readAsString())
      : const CalendarData();

  Future<void> write(CalendarData data) async {
    await file.parent.create(recursive: true);
    final incoming = File('${file.path}.tmp');
    await incoming.writeAsString(jsonEncode(data.toJson()), flush: true);
    await incoming.rename(file.path);
  }
}
