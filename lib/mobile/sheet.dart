import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'store.dart';

/// The rows of the first sheet of an Excel file, or of a CSV file, each by
/// the names in its first line in small letters. Throws an [ApiProblem] with
/// words to show.
List<Map<String, String>> readList(String name, Uint8List bytes) {
  List<List<String>> lines;
  try {
    lines = name.toLowerCase().endsWith('.csv')
        ? _csv(utf8.decode(bytes, allowMalformed: true))
        : _excel(bytes);
  } on ApiProblem {
    rethrow;
  } catch (_) {
    throw const ApiProblem('This file could not be read. Save it as .xlsx and try again.');
  }
  lines.removeWhere((l) => l.every((c) => c.trim().isEmpty));
  if (lines.length < 2) throw const ApiProblem('This list has no rows under its first line.');
  final names = [for (final n in lines.first) n.trim().toLowerCase()];
  return [
    for (final l in lines.skip(1))
      {
        for (final (i, n) in names.indexed)
          if (n.isNotEmpty) n: i < l.length ? l[i].trim() : '',
      },
  ];
}

List<List<String>> _csv(String text) {
  final lines = <List<String>>[], cell = StringBuffer();
  var line = <String>[], quoted = false;
  void endCell() {
    line.add(cell.toString());
    cell.clear();
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write(text[++i]);
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      endCell();
    } else if (c == '\n') {
      endCell();
      lines.add(line);
      line = [];
    } else if (c != '\r' && c != '\uFEFF') {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || line.isNotEmpty) {
    endCell();
    lines.add(line);
  }
  return lines;
}

List<List<String>> _excel(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  XmlDocument? part(String name) {
    final f = zip.findFile(name);
    return f == null ? null : XmlDocument.parse(utf8.decode(f.content as List<int>));
  }

  String words(XmlElement e) =>
      e.descendantElements.where((x) => x.name.local == 't').map((x) => x.innerText).join();
  final shared = [
    for (final e in part('xl/sharedStrings.xml')?.rootElement.childElements ??
        const <XmlElement>[])
      words(e),
  ];
  final sheets = [
    for (final f in zip.files)
      if (RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name)) f.name,
  ]..sort((a, b) => a.length == b.length ? a.compareTo(b) : a.length - b.length);
  if (sheets.isEmpty) throw const ApiProblem('This Excel file has no sheet.');
  final lines = <List<String>>[];
  for (final row in part(sheets.first)!.descendantElements.where((e) => e.name.local == 'row')) {
    final line = <String>[];
    for (final c in row.childElements) {
      // "AB12" is column 28.
      final letters = (c.getAttribute('r') ?? '').replaceAll(RegExp(r'\d'), '');
      final at = letters.isEmpty
          ? line.length
          : letters.codeUnits.fold(0, (n, u) => n * 26 + u - 64) - 1;
      while (line.length < at) {
        line.add('');
      }
      final value =
          c.childElements.where((e) => e.name.local == 'v').firstOrNull?.innerText ?? '';
      line.add(switch (c.getAttribute('t')) {
        's' => shared[int.parse(value)],
        'inlineStr' => words(c),
        _ => value,
      });
    }
    lines.add(line);
  }
  return lines;
}

/// The first of these columns that has something in it.
String cellOf(Map<String, String> row, List<String> names) {
  for (final n in names) {
    if ((row[n] ?? '').isNotEmpty) return row[n]!;
  }
  return '';
}

/// A day as people type it (17.07.2025, 17/7/25), as Excel keeps it, or as the
/// server writes it. Null when it is none of these.
String? dayInCell(String text) {
  final t = text.trim();
  if (RegExp(r'^\d{4}-\d\d-\d\d').hasMatch(t)) return t.substring(0, 10);
  final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})$').firstMatch(t);
  if (m != null) {
    final year = int.parse(m[3]!), month = int.parse(m[2]!), day = int.parse(m[1]!);
    if (month > 12 || day > 31) return null;
    return isoDay(DateTime(year < 100 ? 2000 + year : year, month, day));
  }
  final n = double.tryParse(t);
  // Excel counts days from 30 December 1899.
  return n == null || n < 20000 || n > 80000 ? null : isoDay(DateTime(1899, 12, 30 + n.floor()));
}
