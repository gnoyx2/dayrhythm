import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'biorhythm.dart';
import 'local_files.dart';
import 'lunar_calendar.dart';
import 'profiles.dart';

class ProfilesView extends StatelessWidget {
  const ProfilesView({
    super.key,
    required this.data,
    required this.today,
    required this.onEdit,
    required this.onSave,
    required this.onDeviceAlerts,
  });

  final CalendarData data;
  final DateTime today;
  final ValueChanged<Profile?> onEdit;
  final Future<bool> Function(CalendarData) onSave;
  final ValueChanged<bool> onDeviceAlerts;

  Future<bool> _confirm(
    BuildContext context,
    String prompt,
    String action,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(prompt),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _restore(BuildContext context, String text) async {
    CalendarData incoming;
    try {
      incoming = CalendarData.decode(text);
    } on FormatException {
      message(context, '올바른 바이오리듬 백업 파일을 선택해 주세요.');
      return;
    }
    if (await _confirm(
      context,
      '현재 프로필과 설정을 ${incoming.profiles.length}명의 백업으로 바꿀까요?',
      '복원하기',
    )) {
      final saved = await onSave(incoming);
      if (saved && context.mounted) message(context, '백업 내용을 복원했어요.');
    }
  }

  Future<void> _pickBackup(BuildContext context) async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null || !context.mounted) return;
      const limit = 2 * 1024 * 1024;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > limit) {
          if (context.mounted) message(context, '2MB 이하의 백업 파일을 선택해 주세요.');
          return;
        }
        bytes.add(chunk);
      }
      final text = utf8.decode(bytes.takeBytes());
      if (context.mounted) await _restore(context, text);
    } on Exception {
      if (context.mounted) message(context, '백업 파일을 읽을 수 없어요.');
    }
  }

  Future<void> _pasteBackup(BuildContext context) async {
    var text = '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('백업 내용 붙여넣기'),
        content: TextField(
          onChanged: (input) => text = input,
          decoration: const InputDecoration(labelText: '백업 JSON'),
          minLines: 3,
          maxLines: 6,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text),
            child: const Text('확인'),
          ),
        ],
      ),
    );
    if (value != null && context.mounted) await _restore(context, value);
  }

  Future<void> _delete(BuildContext context, Profile profile) async {
    if (await _confirm(context, '${profile.name} 프로필을 삭제할까요?', '삭제')) {
      await onSave(
        data.copyWith(
          profiles: data.profiles
              .where((item) => item.id != profile.id)
              .toList(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = data.alerts;
    void change(AlertSettings value) => onSave(data.copyWith(alerts: value));
    return ListView(
      primary: false,
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '프로필 ${data.profiles.length}명',
              style: theme.textTheme.titleLarge,
            ),
            FilledButton.icon(
              onPressed: () => onEdit(null),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('프로필 추가'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final profile in data.profiles)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              title: Text(
                profile.memo.isEmpty
                    ? profile.name
                    : '${profile.name} · ${profile.memo}',
              ),
              subtitle: Text(profile.birthLabel),
              selected: profile.id == data.active?.id,
              onTap: () => onSave(data.copyWith(activeId: profile.id)),
              trailing: PopupMenuButton<String>(
                tooltip: '${profile.name} 프로필 옵션',
                onSelected: (action) {
                  if (action == 'edit') {
                    onEdit(profile);
                  } else {
                    _delete(context, profile);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('수정')),
                  PopupMenuItem(value: 'delete', child: Text('삭제')),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        Text('위험일 알림', style: theme.textTheme.titleLarge),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('앱을 열 때 위험일 알려 주기'),
          value: settings.enabled,
          onChanged: (value) => change(settings.copyWith(enabled: value)),
        ),
        Wrap(
          spacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DropdownButton<int>(
              value: settings.lead,
              items: [
                for (final days in AlertSettings.leadOptions)
                  DropdownMenuItem(value: days, child: Text('$days일 전부터')),
              ],
              onChanged: (days) => change(settings.copyWith(lead: days)),
            ),
            DropdownButton<RiskFilter>(
              value: settings.filter,
              items: [
                for (final filter in RiskFilter.values)
                  DropdownMenuItem(value: filter, child: Text(filter.label)),
              ],
              onChanged: (filter) => change(settings.copyWith(filter: filter)),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('모든 프로필의 위험일 알림 받기'),
          value: settings.allProfiles,
          onChanged: (value) => change(settings.copyWith(allProfiles: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('기기 알림으로도 받기'),
          value: settings.device,
          onChanged: onDeviceAlerts,
        ),
        const Divider(),
        Text('워치 연동', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('페어링된 워치에서 데이리듬을 열면 이 폰에서 선택한 프로필의 지수를 볼 수 있어요.'),
        const SizedBox(height: 20),
        Text('백업 및 복원', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('프로필과 설정은 이 기기에 저장돼요. 다른 기기로 옮길 때는 백업 파일을 사용하세요.'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => saveTextFile(
                context,
                '데이리듬_백업_${isoDate(today)}.json',
                data.backup(),
                'application/json',
              ),
              child: const Text('백업 파일 저장'),
            ),
            OutlinedButton(
              onPressed: () => _pickBackup(context),
              child: const Text('파일에서 복원'),
            ),
            TextButton(
              onPressed: () => copyText(context, data.backup()),
              child: const Text('백업 내용 복사'),
            ),
            TextButton(
              onPressed: () => _pasteBackup(context),
              child: const Text('붙여넣어 복원'),
            ),
          ],
        ),
        const Divider(),
        const Text('신체 21일 · 감성 28일 · 지성 33일\n바이오리듬은 생년월일로 계산한 참고용 지표입니다.'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: '데이리듬'),
            child: const Text('오픈소스 라이선스'),
          ),
        ),
      ],
    );
  }
}

class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key, this.profile});
  final Profile? profile;

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  late final _name = TextEditingController(text: widget.profile?.name);
  late final _memo = TextEditingController(text: widget.profile?.memo);
  late final _year = TextEditingController(
    text: widget.profile?.year.toString(),
  );
  late final _month = TextEditingController(
    text: widget.profile?.month.toString(),
  );
  late final _day = TextEditingController(text: widget.profile?.day.toString());
  late bool _lunar = widget.profile?.lunar ?? false;
  late bool _leap = widget.profile?.leap ?? false;
  String? _error;

  bool get _canLeap =>
      _lunar &&
      LunarDate.leapMonth(int.tryParse(_year.text) ?? 0) ==
          int.tryParse(_month.text) &&
      (int.tryParse(_month.text) ?? 0) > 0;

  Profile _profile(String id) => Profile(
    id: id,
    name: _name.text.trim(),
    memo: _memo.text.trim(),
    year: int.tryParse(_year.text) ?? 0,
    month: int.tryParse(_month.text) ?? 0,
    day: int.tryParse(_day.text) ?? 0,
    lunar: _lunar,
    leap: _canLeap && _leap,
  );

  @override
  void dispose() {
    for (final controller in [_name, _memo, _year, _month, _day]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final profile = _profile(widget.profile?.id ?? newProfileId());
    final birth = profile.solarBirth;
    final lowerYear = (widget.profile?.year ?? 1900).clamp(1000, 1900);
    if (profile.name.isEmpty) {
      setState(() => _error = '이름이나 별명을 입력해 주세요.');
    } else if (birth == null ||
        profile.year < lowerYear ||
        birth.isAfter(todayDate())) {
      setState(() => _error = '생년월일과 달력 종류를 확인해 주세요.');
    } else {
      Navigator.pop(context, profile);
    }
  }

  Widget _number(TextEditingController controller, String label, int length) =>
      TextField(
        controller: controller,
        decoration: InputDecoration(labelText: label, counterText: ''),
        keyboardType: TextInputType.number,
        maxLength: length,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {
          if (!_canLeap) _leap = false;
          _error = null;
        }),
      );

  @override
  Widget build(BuildContext context) {
    final solar = _profile('').solarBirth;
    return AlertDialog(
      title: Text(widget.profile == null ? '프로필 추가' : '프로필 수정'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: '이름 또는 별명',
              counterText: '',
            ),
            maxLength: 20,
          ),
          TextField(
            controller: _memo,
            decoration: const InputDecoration(
              labelText: '메모 (선택)',
              counterText: '',
            ),
            maxLength: 12,
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('양력')),
              ButtonSegment(value: true, label: Text('음력')),
            ],
            selected: {_lunar},
            onSelectionChanged: (selection) => setState(() {
              _lunar = selection.single;
              if (!_canLeap) _leap = false;
              _error = null;
            }),
          ),
          Row(
            children: [
              Expanded(flex: 2, child: _number(_year, '태어난 해', 4)),
              const SizedBox(width: 8),
              Expanded(child: _number(_month, '월', 2)),
              const SizedBox(width: 8),
              Expanded(child: _number(_day, '일', 2)),
            ],
          ),
          if (_canLeap)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('윤달'),
              value: _leap,
              onChanged: (value) => setState(() => _leap = value ?? false),
            ),
          if (_lunar && solar != null) Text('양력 ${isoDate(solar)}'),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(onPressed: _save, child: const Text('저장하고 리듬 보기')),
      ],
    );
  }
}
