import 'dart:typed_data';

class LegacyDocReader {
  const LegacyDocReader._();

  static String? read(Uint8List bytes) {
    try {
      final file = _Compound(bytes);
      final doc = file.stream('WordDocument');
      if (doc == null || doc.length < 0x1AA) return null;
      final fib = ByteData.sublistView(doc);
      if (fib.getUint16(0, Endian.little) != 0xA5EC) return null;
      final flags = fib.getUint16(0x0A, Endian.little);
      if (flags & 0x0100 != 0) return null;
      final table = file.stream(flags & 0x0200 != 0 ? '1Table' : '0Table');
      if (table == null) return null;
      final bodyLength = fib.getUint32(0x4C, Endian.little);
      var at = fib.getUint32(0x1A2, Endian.little);
      final end = at + fib.getUint32(0x1A6, Endian.little);
      final data = ByteData.sublistView(table);
      while (at < end && table[at] == 1) {
        at += 3 + data.getUint16(at + 1, Endian.little);
      }
      if (at >= end || table[at] != 2) return null;
      final size = data.getUint32(at + 1, Endian.little);
      final plc = at + 5;
      final pieces = (size - 4) ~/ 12;
      final units = <int>[];
      for (var i = 0; i < pieces; i++) {
        final from = data.getUint32(plc + i * 4, Endian.little);
        var to = data.getUint32(plc + (i + 1) * 4, Endian.little);
        if (from >= bodyLength) break;
        if (to > bodyLength) to = bodyLength;
        final descriptor = plc + (pieces + 1) * 4 + i * 8;
        final fc = data.getUint32(descriptor + 2, Endian.little);
        final compressed = fc & 0x40000000 != 0;
        var offset = fc & 0x3FFFFFFF;
        if (compressed) offset ~/= 2;
        for (var c = 0; c < to - from; c++) {
          units.add(
            compressed
                ? _cp1252(doc[offset + c])
                : fib.getUint16(offset + c * 2, Endian.little),
          );
        }
      }
      return _plain(units);
    } catch (_) {
      return null;
    }
  }

  static int _cp1252(int b) =>
      const {
        0x85: 0x2026,
        0x91: 0x2018,
        0x92: 0x2019,
        0x93: 0x201C,
        0x94: 0x201D,
        0x95: 0x2022,
        0x96: 0x2013,
        0x97: 0x2014,
      }[b] ??
      b;

  static String _plain(List<int> units) {
    final out = StringBuffer();
    final fields = <bool>[];
    for (final u in units) {
      if (u == 0x13) {
        fields.add(true);
      } else if (u == 0x14 && fields.isNotEmpty) {
        fields.last = false;
      } else if (u == 0x15 && fields.isNotEmpty) {
        fields.removeLast();
      } else if (fields.contains(true)) {
        continue;
      } else if (u == 0x0D || u == 0x0B || u == 0x0C || u == 0x07) {
        out.write('\n');
      } else if (u == 0x09) {
        out.write(' ');
      } else if (u == 0x1E) {
        out.write('-');
      } else if (u >= 0x20) {
        out.writeCharCode(u);
      }
    }
    return out.toString();
  }
}

class _Compound {
  _Compound(this.bytes) : data = ByteData.sublistView(bytes) {
    const magic = [0xD0, 0xCF, 0x11, 0xE0];
    for (var i = 0; i < 4; i++) {
      if (bytes[i] != magic[i]) throw const FormatException('not OLE');
    }
    sector = 1 << _u16(30);
    final fatSectors = <int>[];
    for (var i = 0; i < 109 && fatSectors.length < _u32(44); i++) {
      fatSectors.add(_u32(76 + i * 4));
    }
    var difat = _u32(68);
    while (fatSectors.length < _u32(44) && difat < 0xFFFFFFFA) {
      final base = (difat + 1) * sector;
      for (var i = 0; i < sector ~/ 4 - 1; i++) {
        if (fatSectors.length < _u32(44)) fatSectors.add(_u32(base + i * 4));
      }
      difat = _u32(base + sector - 4);
    }
    for (final s in fatSectors) {
      for (var i = 0; i < sector ~/ 4; i++) {
        fat.add(_u32((s + 1) * sector + i * 4));
      }
    }
  }

  final Uint8List bytes;
  final ByteData data;
  late final int sector;
  final List<int> fat = [];

  int _u16(int at) => data.getUint16(at, Endian.little);
  int _u32(int at) => data.getUint32(at, Endian.little);

  Uint8List _chain(int start) {
    final out = BytesBuilder();
    var s = start;
    var guard = 0;
    while (s < 0xFFFFFFFA && guard++ <= fat.length) {
      final from = (s + 1) * sector;
      final to = from + sector;
      out.add(bytes.sublist(from, to > bytes.length ? bytes.length : to));
      s = fat[s];
    }
    return out.toBytes();
  }

  Uint8List? stream(String name) {
    final directory = _chain(_u32(48));
    final view = ByteData.sublistView(directory);
    int? rootStart;
    for (var at = 0; at + 128 <= directory.length; at += 128) {
      final length = view.getUint16(at + 64, Endian.little);
      if (length < 2 || length > 64) continue;
      final entry = String.fromCharCodes([
        for (var i = 0; i < length - 2; i += 2)
          view.getUint16(at + i, Endian.little),
      ]);
      final start = view.getUint32(at + 116, Endian.little);
      final size = view.getUint32(at + 120, Endian.little);
      if (directory[at + 66] == 5) rootStart = start;
      if (entry != name) continue;
      if (size >= _u32(56)) return _chain(start).sublist(0, size);
      final mini = _chain(rootStart!);
      final miniFat = ByteData.sublistView(_chain(_u32(60)));
      final out = BytesBuilder();
      var s = start;
      while (s < 0xFFFFFFFA && out.length < size) {
        out.add(mini.sublist(s * 64, s * 64 + 64));
        s = miniFat.getUint32(s * 4, Endian.little);
      }
      return out.toBytes().sublist(0, size);
    }
    return null;
  }
}
