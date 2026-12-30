import 'dart:io';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'eeprom_file_helper.dart';

const MethodChannel _channel =
    MethodChannel('com.example.engineer_schedule_app/eeprom_files');

Future<PickedEepromFile?> pickEepromTextFile() async {
  if (!Platform.isAndroid) {
    throw UnsupportedError('Use Paste .txt Hex on this platform.');
  }
  final raw = await _channel.invokeMapMethod<String, dynamic>('pickTextFile');
  if (raw == null) return null;
  final name = (raw['name'] as String?)?.trim();
  final content = raw['content'] as String?;
  if (content == null) return null;
  return PickedEepromFile(
    name: (name != null && name.isNotEmpty) ? name : 'eeprom.txt',
    content: content,
  );
}

Future<void> saveOrShareEepromFile({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final xFile = XFile.fromData(bytes, mimeType: mimeType, name: fileName);
  await Share.shareXFiles([xFile], subject: fileName);
}
