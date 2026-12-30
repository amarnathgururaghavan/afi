import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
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

String _safeFileName(String raw) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._\-]'), '_');
  return cleaned.isEmpty ? 'eeprom.txt' : cleaned;
}

String _cleanMimeType(String raw) {
  final base = raw.split(';').first.trim();
  return base.isEmpty ? 'text/plain' : base;
}

/// On mobile/native platforms, writes each dump to a real temp file with its
/// exact filename (avoiding `share_plus` UUID/MIME-extension bugs on Android)
/// and opens a single native share/save sheet.
Future<void> saveOrShareEepromFiles(List<EepromExportFile> files) async {
  if (files.isEmpty) return;
  final dir = await getTemporaryDirectory();
  final exportDir = Directory('${dir.path}${Platform.pathSeparator}eeprom_exports');
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }

  final xFiles = <XFile>[];
  for (final f in files) {
    final safeName = _safeFileName(f.fileName);
    final outFile = File('${exportDir.path}${Platform.pathSeparator}$safeName');
    await outFile.writeAsBytes(f.bytes, flush: true);
    xFiles.add(
      XFile(
        outFile.path,
        mimeType: _cleanMimeType(f.mimeType),
        name: safeName,
      ),
    );
  }

  final subject = xFiles.length == 1
      ? xFiles.first.name
      : 'EEPROM dumps (${xFiles.map((f) => f.name).join(', ')})';
  await Share.shareXFiles(xFiles, subject: subject);
}
