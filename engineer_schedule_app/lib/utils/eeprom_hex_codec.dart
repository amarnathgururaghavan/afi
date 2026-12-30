import 'dart:typed_data';

const int kEepromSize = 32768;

/// IEEE 802.3 CRC32 lookup table (matches dashboard, Edge Functions, and ESP8266).
final Uint32List _crc32Table = () {
  final table = Uint32List(256);
  for (var i = 0; i < 256; i++) {
    var c = i;
    for (var j = 0; j < 8; j++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    table[i] = c & 0xFFFFFFFF;
  }
  return table;
}();

String eepromCrc32Hex(Uint8List bytes) {
  var c = 0xFFFFFFFF;
  for (var i = 0; i < bytes.length; i++) {
    c = _crc32Table[(c ^ bytes[i]) & 0xFF] ^ (c >>> 8);
  }
  final out = (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  return out.toRadixString(16).toUpperCase().padLeft(8, '0');
}

String sanitizeEepromLabel(String raw) {
  final cleaned = raw
      .trim()
      .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
  if (cleaned.isEmpty) return 'eeprom';
  return cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned;
}

String eepromChipHex(int chipAddr) => chipAddr == 81 ? '0x51' : '0x50';

int eepromChipIndex(int chipAddr) => chipAddr == 81 ? 2 : 1;

class ParsedEepromHex {
  final Uint8List bytes;
  final int uniqueCount;
  final int duplicates;
  final int outOfRange;
  final int oddNibbles;
  final String crc32;

  const ParsedEepromHex({
    required this.bytes,
    required this.uniqueCount,
    required this.duplicates,
    required this.outOfRange,
    required this.oddNibbles,
    required this.crc32,
  });

  bool get isValid =>
      uniqueCount == kEepromSize &&
      duplicates == 0 &&
      outOfRange == 0 &&
      oddNibbles == 0;

  String get errorSummary {
    final reasons = <String>[];
    if (uniqueCount != kEepromSize) {
      reasons.add('$uniqueCount/$kEepromSize unique bytes');
    }
    if (duplicates > 0) reasons.add('$duplicates duplicate address(es)');
    if (outOfRange > 0) reasons.add('$outOfRange out-of-range byte(s)');
    if (oddNibbles > 0) reasons.add('$oddNibbles malformed hex token(s)');
    return reasons.join(', ');
  }
}

/// Tolerant parser for EEPROM `.txt` hex dump files (matching `download.py`,
/// `upload.py`, and the standalone dashboard).
ParsedEepromHex parseEepromHexDump(String text) {
  final out = Uint8List(kEepromSize);
  final seen = Uint8List(kEepromSize);
  var cursor = 0;
  var duplicates = 0;
  var outOfRange = 0;
  var oddNibbles = 0;

  final hexAddrRe = RegExp(r'^[0-9a-fA-F]+$');
  final lines = text.split(RegExp(r'\r?\n'));

  for (var line in lines) {
    final hashPos = line.indexOf('#');
    if (hashPos >= 0) line = line.substring(0, hashPos);
    final slashPos = line.indexOf('//');
    if (slashPos >= 0) line = line.substring(0, slashPos);
    line = line.trim();
    if (line.isEmpty) continue;

    var addr = cursor;
    var hexPart = line;
    final colonPos = line.indexOf(':');
    if (colonPos >= 0) {
      final addrPart = line.substring(0, colonPos).trim();
      if (hexAddrRe.hasMatch(addrPart) && addrPart.length <= 8) {
        addr = int.parse(addrPart, radix: 16);
        hexPart = line.substring(colonPos + 1);
      }
    }

    final parsedBytes = <int>[];
    final tok = StringBuffer();
    for (var i = 0; i <= hexPart.length; i++) {
      final ch = i < hexPart.length ? hexPart.codeUnitAt(i) : 0x20;
      final isHex = (ch >= 0x30 && ch <= 0x39) ||
          (ch >= 0x41 && ch <= 0x46) ||
          (ch >= 0x61 && ch <= 0x66);
      if (isHex) {
        tok.writeCharCode(ch);
        if (tok.length == 2) {
          parsedBytes.add(int.parse(tok.toString(), radix: 16));
          tok.clear();
        }
      } else {
        if (tok.length == 1) oddNibbles++;
        tok.clear();
      }
    }

    for (var i = 0; i < parsedBytes.length; i++) {
      final pos = addr + i;
      if (pos < 0 || pos >= kEepromSize) {
        outOfRange++;
      } else {
        if (seen[pos] != 0) duplicates++;
        seen[pos] = 1;
        out[pos] = parsedBytes[i];
      }
    }
    cursor = addr + parsedBytes.length;
  }

  var uniqueCount = 0;
  for (var i = 0; i < kEepromSize; i++) {
    if (seen[i] != 0) uniqueCount++;
  }

  return ParsedEepromHex(
    bytes: out,
    uniqueCount: uniqueCount,
    duplicates: duplicates,
    outOfRange: outOfRange,
    oddNibbles: oddNibbles,
    crc32: eepromCrc32Hex(out),
  );
}
