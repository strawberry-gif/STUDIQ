import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:xml/xml.dart';

import 'legacy_doc_reader.dart';

class ExtractionException implements Exception {
  const ExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ExtractedDocument {
  const ExtractedDocument({required this.text, required this.pageCount});

  final String text;
  final int pageCount;
}

class DocumentExtractor {
  const DocumentExtractor._();

  static const supportedExtensions = [
    'pdf',
    'doc',
    'docx',
    'txt',
    'md',
    'markdown',
  ];

  static Future<ExtractedDocument> extract(
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    if (!supportedExtensions.contains(ext)) {
      throw const ExtractionException(
        'This file type is not supported. Please choose a PDF, DOC, DOCX, TXT or MD file.',
      );
    }
    if (bytes.isEmpty) {
      throw const ExtractionException('This file is empty.');
    }
    final result = await compute(_extractInIsolate, {
      'bytes': bytes,
      'ext': ext,
    });
    final error = result['error'] as String?;
    if (error != null) throw ExtractionException(error);
    return ExtractedDocument(
      text: result['text'] as String,
      pageCount: result['pages'] as int,
    );
  }
}

Map<String, Object?> _extractInIsolate(Map<String, Object?> args) {
  final bytes = args['bytes'] as Uint8List;
  final ext = args['ext'] as String;
  try {
    late final String raw;
    var pages = 0;
    switch (ext) {
      case 'pdf':
        final pdf = _extractPdf(bytes);
        raw = pdf.$1;
        pages = pdf.$2;
      case 'docx':
        raw = _extractDocx(bytes);
      case 'doc':
        final isZip = bytes.length > 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
        final text = isZip ? _extractDocx(bytes) : LegacyDocReader.read(bytes);
        if (text == null) {
          throw const ExtractionException(
            'STUDIQ could not read this .doc file. It may be damaged, '
            'password-protected or not a Word file. Save it as DOCX or PDF '
            'and upload it again.',
          );
        }
        raw = text;
      default:
        raw = _extractTxt(bytes);
    }
    final cleaned = TextCleaner.clean(raw);
    if (cleaned.trim().isEmpty) {
      throw const ExtractionException(
        'No readable text was found in this document.',
      );
    }
    if (cleaned.length < 80) {
      throw const ExtractionException(
        'This document has too little text to build study activities from.',
      );
    }
    return {'text': cleaned, 'pages': pages};
  } on ExtractionException catch (e) {
    return {'error': e.message};
  } catch (_) {
    return {
      'error': 'STUDIQ could not read this file. It may be damaged or in an unexpected format.',
    };
  }
}

(String, int) _extractPdf(Uint8List bytes) {
  PdfDocument document;
  try {
    document = PdfDocument(inputBytes: bytes);
  } catch (e) {
    final message = e.toString().toLowerCase();
    if (message.contains('password') || message.contains('encrypt')) {
      throw const ExtractionException(
        'This PDF is password-protected. Remove the password and upload it again.',
      );
    }
    throw const ExtractionException(
      'This PDF could not be opened. It may be damaged.',
    );
  }
  try {
    final count = document.pages.count;
    final extractor = PdfTextExtractor(document);
    final pageTexts = <String>[];
    for (var i = 0; i < count; i++) {
      try {
        pageTexts.add(
          extractor.extractText(startPageIndex: i, endPageIndex: i),
        );
      } catch (_) {
        pageTexts.add('');
      }
    }
    final letters = pageTexts.fold<int>(
      0,
      (sum, t) => sum + RegExp(r'[A-Za-z\u00C0-\u024F]').allMatches(t).length,
    );
    if (count == 0 || letters / count < 25) {
      throw const ExtractionException(
        'This looks like a scanned PDF (images of pages) with no selectable text. '
        'STUDIQ does not include OCR yet, so it cannot read scanned documents. '
        'Use a PDF with real text, or export the document as DOCX.',
      );
    }
    return (_stripRepeatedLines(pageTexts), count);
  } finally {
    document.dispose();
  }
}

String _stripRepeatedLines(List<String> pageTexts) {
  final pageLines = pageTexts
      .map((t) => t.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n'))
      .toList();
  final counts = <String, int>{};
  String key(String line) =>
      line.trim().toLowerCase().replaceAll(RegExp(r'\d+'), '#');
  if (pageLines.length >= 3) {
    for (final lines in pageLines) {
      final seen = <String>{};
      for (final line in lines) {
        final k = key(line);
        if (k.isEmpty || k.length > 80) continue;
        if (seen.add(k)) counts[k] = (counts[k] ?? 0) + 1;
      }
    }
  }
  final threshold = pageLines.length >= 3
      ? (pageLines.length * 0.5).ceil().clamp(3, 1 << 30)
      : 1 << 30;
  final buffer = StringBuffer();
  for (final lines in pageLines) {
    for (final line in lines) {
      final k = key(line);
      if (k.isNotEmpty && (counts[k] ?? 0) >= threshold) continue;
      buffer.writeln(line);
    }
    buffer.writeln();
  }
  return buffer.toString();
}

String _extractDocx(Uint8List bytes) {
  Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    final isOle =
        bytes.length > 4 &&
        bytes[0] == 0xD0 &&
        bytes[1] == 0xCF &&
        bytes[2] == 0x11 &&
        bytes[3] == 0xE0;
    if (isOle) {
      throw const ExtractionException(
        'This Word file is password-protected or uses an old format. '
        'Remove the password or save it as a normal DOCX, then upload it again.',
      );
    }
    throw const ExtractionException(
      'This DOCX file could not be opened. It may be damaged.',
    );
  }
  final entry = archive.findFile('word/document.xml');
  if (entry == null) {
    throw const ExtractionException(
      'This file does not look like a valid Word document.',
    );
  }
  final content = entry.content as List<int>;
  final xml = XmlDocument.parse(utf8.decode(content, allowMalformed: true));
  final bodies = xml.findAllElements('w:body');
  if (bodies.isEmpty) return '';
  final out = StringBuffer();
  _walkBody(bodies.first, out);
  return out.toString();
}

void _walkBody(XmlElement parent, StringBuffer out) {
  for (final node in parent.children.whereType<XmlElement>()) {
    switch (node.name.qualified) {
      case 'w:p':
        final line = _paragraph(node);
        if (line.isNotEmpty) out.writeln(line);
      case 'w:tbl':
        _table(node, out);
      case 'w:sdt':
        final inner = node.findElements('w:sdtContent');
        for (final c in inner) {
          _walkBody(c, out);
        }
    }
  }
}

String _paragraphText(XmlElement p) {
  final buffer = StringBuffer();
  for (final e in p.descendants.whereType<XmlElement>()) {
    switch (e.name.qualified) {
      case 'w:t':
        buffer.write(e.innerText);
      case 'w:tab':
        buffer.write(' ');
      case 'w:br':
      case 'w:cr':
        buffer.write(' ');
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _paragraph(XmlElement p) {
  final text = _paragraphText(p);
  if (text.isEmpty) return '';
  final props = p.findElements('w:pPr').firstOrNull;
  final style = props
      ?.findElements('w:pStyle')
      .firstOrNull
      ?.getAttribute('w:val')
      ?.toLowerCase();
  if (style != null &&
      (style.startsWith('heading') ||
          style == 'title' ||
          style == 'subtitle')) {
    return '# $text';
  }
  final numbered = props?.findElements('w:numPr').firstOrNull != null;
  return numbered ? '\u2022 $text' : text;
}

void _table(XmlElement table, StringBuffer out) {
  for (final row in table.findElements('w:tr')) {
    final cells = row
        .findElements('w:tc')
        .map(
          (c) => c
              .findElements('w:p')
              .map(_paragraphText)
              .where((t) => t.isNotEmpty)
              .join(' '),
        )
        .toList();
    final filled = cells.where((c) => c.isNotEmpty).toList();
    if (filled.isEmpty) continue;
    if (cells.length == 2 && filled.length == 2) {
      out.writeln('${cells[0]}: ${cells[1]}');
    } else {
      out.writeln(filled.join(' | '));
    }
  }
}

String _extractTxt(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    final units = <int>[];
    for (var i = 2; i + 1 < bytes.length; i += 2) {
      units.add(bytes[i] | (bytes[i + 1] << 8));
    }
    return String.fromCharCodes(units);
  }

  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    final units = <int>[];
    for (var i = 2; i + 1 < bytes.length; i += 2) {
      units.add((bytes[i] << 8) | bytes[i + 1]);
    }
    return String.fromCharCodes(units);
  }
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.startsWith('\uFEFF') ? text.substring(1) : text;
}

class TextCleaner {
  const TextCleaner._();

  static final _bullet = RegExp(
    r'^([\u2022\u25CF\u25AA\u25E6\-\*]|\(?\d{1,2}[.)]|[a-zA-Z][.)])\s',
  );
  static final _pageNumber = RegExp(
    r'^(page\s*)?\d{1,4}(\s*(of|/)\s*\d{1,4})?$',
    caseSensitive: false,
  );

  static final _artifact = RegExp(
    r'(\.{4,}|(\. ){4,})\s*\d+$|^(https?://|www\.)\S+$|^(copyright\b|\u00A9)|all rights reserved|^(figure|fig\.|table)\s*\d+([.\-]\d+)*\s*$',
    caseSensitive: false,
  );

  static final _runningHeader = RegExp(
    r'\b(page|chapter|module|lesson|unit|university|college|school|institute|confidential|reviewer|handout|semester)\b',
    caseSensitive: false,
  );

  static String clean(String raw) {
    var text = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\f', '\n')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u00AD', '');
    text = text.replaceAll(
      RegExp(r'[\u0000-\u0008\u000B\u000E-\u001F\u007F\uFFFD]'),
      '',
    );
    text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
    final lines = text.split('\n').map((l) => l.trim());
    final out = <String>[];
    for (final line in lines) {
      if (line.isEmpty) {
        if (out.isNotEmpty && out.last.isNotEmpty) out.add('');
        continue;
      }
      if (_pageNumber.hasMatch(line) || _artifact.hasMatch(line)) continue;
      if (out.isNotEmpty &&
          out.last.isNotEmpty &&
          _shouldJoin(out.last, line)) {
        final prev = out.removeLast();
        final dehyphenate =
            prev.endsWith('-') && RegExp(r'^[a-z]').hasMatch(line);
        out.add(
          dehyphenate
              ? prev.substring(0, prev.length - 1) + line
              : '$prev $line',
        );
      } else {
        out.add(line);
      }
    }
    final repeats = <String, int>{};
    for (final line in out) {
      if (line.length < 40 && _runningHeader.hasMatch(line)) {
        repeats.update(line, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final seen = <String>{};
    final unique = <String>[];
    for (final line in out) {
      if ((repeats[line] ?? 0) >= 3) continue;
      if (line.length >= 40) {
        final key = line.toLowerCase().replaceAll(RegExp(r'\W+'), ' ');
        if (!seen.add(key)) continue;
      }
      if (line.isEmpty && unique.isNotEmpty && unique.last.isEmpty) continue;
      unique.add(line);
    }
    return unique.join('\n').trim();
  }

  static bool _shouldJoin(String prev, String cur) {
    if (prev.startsWith('# ') || cur.startsWith('# ')) return false;
    if (_bullet.hasMatch(cur) || cur.startsWith('\u2022')) return false;
    if (RegExp(r'[.!?:;]$').hasMatch(prev)) return false;
    if (RegExp(r'^[a-z]').hasMatch(cur)) return true;
    return prev.length >= 70 && !prev.contains(': ');
  }
}
