import 'dart:typed_data';

import 'eeprom_file_helper_io.dart'
    if (dart.library.html) 'eeprom_file_helper_web.dart' as platform_helper;

class PickedEepromFile {
  final String name;
  final String content;

  const PickedEepromFile({required this.name, required this.content});
}

Future<PickedEepromFile?> pickEepromTextFile() =>
    platform_helper.pickEepromTextFile();

Future<void> saveOrShareEepromFile({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) =>
    platform_helper.saveOrShareEepromFile(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
