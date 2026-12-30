import 'dart:typed_data';

import 'eeprom_file_helper_io.dart'
    if (dart.library.html) 'eeprom_file_helper_web.dart' as platform_helper;

class PickedEepromFile {
  final String name;
  final String content;

  const PickedEepromFile({required this.name, required this.content});
}

class EepromExportFile {
  final Uint8List bytes;
  final String fileName;
  final String mimeType;

  const EepromExportFile({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });
}

Future<PickedEepromFile?> pickEepromTextFile() =>
    platform_helper.pickEepromTextFile();

Future<void> saveOrShareEepromFile({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) =>
    platform_helper.saveOrShareEepromFiles([
      EepromExportFile(bytes: bytes, fileName: fileName, mimeType: mimeType),
    ]);

Future<void> saveOrShareEepromFiles(List<EepromExportFile> files) =>
    platform_helper.saveOrShareEepromFiles(files);
