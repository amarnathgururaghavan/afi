import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'eeprom_file_helper.dart';

Future<PickedEepromFile?> pickEepromTextFile() {
  final completer = Completer<PickedEepromFile?>();
  final input = html.FileUploadInputElement()..accept = '.txt,text/plain';
  input.style.display = 'none';
  html.document.body?.children.add(input);

  void cleanup() {
    input.remove();
  }

  input.onChange.first.then((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.first;
    final reader = html.FileReader();
    reader.onLoadEnd.first.then((_) {
      cleanup();
      final result = reader.result;
      if (result is String) {
        if (!completer.isCompleted) {
          completer.complete(
            PickedEepromFile(name: file.name, content: result),
          );
        }
      } else {
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('Could not read file contents as text.'),
          );
        }
      }
    });
    reader.onError.first.then((_) {
      cleanup();
      if (!completer.isCompleted) {
        completer.completeError(StateError('Failed to read selected file.'));
      }
    });
    reader.readAsText(file);
  });

  // Fallback cleanup if the user cancels the browser picker dialog.
  html.window.onFocus.first.then((_) {
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!completer.isCompleted) {
        cleanup();
        completer.complete(null);
      }
    });
  });

  input.click();
  return completer.future;
}

Future<void> saveOrShareEepromFiles(List<EepromExportFile> files) async {
  for (final f in files) {
    final blob = html.Blob([f.bytes], f.mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', f.fileName)
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    html.document.body?.children.remove(anchor);
    Future<void>.delayed(
      const Duration(seconds: 10),
      () => html.Url.revokeObjectUrl(url),
    );
    if (files.length > 1) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
}
