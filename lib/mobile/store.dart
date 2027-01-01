import 'dart:typed_data';

typedef Json = Map<String, dynamic>;

/// Something the server refused or that never reached it, in words to show.
class ApiProblem implements Exception {
  const ApiProblem(this.text, [this.status = 0]);
  final String text;
  final int status;
  @override
  String toString() => text;
}

/// Sent as "none". A plain null is left out of what is sent.
class Cleared {
  const Cleared();
}

/// Where the newer pages read and write: the APEPS server, or a stand-in with
/// made-up data that gives the same answers. So each page is written once.
abstract interface class Store {
  Future<dynamic> get(String path);
  Future<dynamic> post(String path, [Json body]);
  Future<dynamic> patch(String path, Json body);
  Future<dynamic> put(String path, Json body);
  Future<dynamic> delete(String path);

  /// A file the server makes, such as a blank Excel sheet.
  Future<Uint8List> file(String path);

  /// Asks [place] where to put a file, puts it there and gives back its key.
  Future<String> sendFile(String place, Json ask, String type, Uint8List bytes);
}

/// The rows of a list the server sent.
List<Json> rowsOf(Object? answer) => ((answer is Map ? answer['rows'] : answer)
        as List? ?? const [])
    .cast<Json>();

/// "2026-12-31", as the server writes a day.
String isoDay(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// A date with no time, or the day in India of a moment.
DateTime dayOf(Object? v) {
  final text = '$v';
  if (text.length == 10) return DateTime.parse(text);
  final d = inIndia(v);
  return DateTime(d.year, d.month, d.day);
}

DateTime inIndia(Object? v) =>
    DateTime.parse('$v').toUtc().add(const Duration(hours: 5, minutes: 30));

/// Whole numbers come back whole, so a phone writes "2 days" and not "2.0 days".
num numOf(Object? v) {
  final n = v is num ? v : num.tryParse('$v') ?? 0;
  return n.isFinite && n == n.truncate() ? n.truncate() : n;
}

/// Empty when the server has nothing.
String textOf(Object? v) => v == null ? '' : '$v';
