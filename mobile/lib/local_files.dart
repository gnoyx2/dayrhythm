import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<void> saveTextFile(
  BuildContext context,
  String fileName,
  String text,
  String mimeType,
) async {
  try {
    final result = await FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(text)),
      mimeType: mimeType,
    );
    if (result != null && context.mounted) message(context, '파일을 저장했어요.');
  } on Exception {
    if (context.mounted) message(context, '파일을 저장할 수 없어요.');
  }
}

Future<void> copyText(BuildContext context, String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) message(context, '클립보드에 복사했어요.');
  } on PlatformException {
    if (context.mounted) message(context, '클립보드에 복사할 수 없어요.');
  }
}
