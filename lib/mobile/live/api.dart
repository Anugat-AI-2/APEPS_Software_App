import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../store.dart';

export '../store.dart' show ApiProblem;

/// Talks to the APEPS server.
class Api implements Store {
  Api(this.server, {http.Client? client}) : _client = client ?? http.Client();
  final String server;
  final http.Client _client;
  static const _wait = Duration(seconds: 25);
  static const noConnection =
      'No connection to the server. Check the internet and try again.';

  /// Says who is asking. Changes when somebody else signs in.
  Map<String, String> signIn = const {};

  /// The dealership being worked in, for people who have more than one.
  String? unit;

  /// The test account a tester looks through. The server refuses anybody else.
  String? actAs;

  /// Set when people really sign in: a fresh proof of who they are.
  Future<Map<String, String>> Function()? proof;

  /// Told when the server no longer knows this person.
  void Function()? onSignedOut;

  @override
  Future<dynamic> get(String path) => _send('GET', path);
  @override
  Future<dynamic> post(String path, [Json body = const {}]) =>
      _send('POST', path, body);
  @override
  Future<dynamic> patch(String path, Json body) => _send('PATCH', path, body);
  @override
  Future<dynamic> put(String path, Json body) => _send('PUT', path, body);
  @override
  Future<dynamic> delete(String path) => _send('DELETE', path);

  @override
  Future<Uint8List> file(String path) async => (await _ask('GET', path)).bodyBytes;

  Future<dynamic> _send(String method, String path, [Map<String, Object?>? body]) async {
    final text = utf8.decode((await _ask(method, path, body)).bodyBytes);
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<http.Response> _ask(String method, String path,
      [Map<String, Object?>? body]) async {
    final ask = http.Request(method, Uri.parse('$server$path'))
      ..headers.addAll({
        ...proof == null ? signIn : await proof!(),
        'x-unit-id': ?unit,
        'x-act-as': ?actAs,
      });
    if (body != null) {
      ask
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode({
          for (final e in body.entries)
            if (e.value != null) e.key: e.value is Cleared ? null : e.value,
        });
    }
    final http.Response answer;
    try {
      answer = await http.Response.fromStream(await _client.send(ask).timeout(_wait))
          .timeout(_wait);
    } on Exception {
      throw const ApiProblem(noConnection);
    }
    if (answer.statusCode < 300) return answer;
    if (answer.statusCode == 401) onSignedOut?.call();
    throw ApiProblem(_why(answer.statusCode, utf8.decode(answer.bodyBytes, allowMalformed: true)), answer.statusCode);
  }

  static final _id = RegExp(r"\s*'?[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}'?");

  static String _why(int status, String text) {
    if (status == 401) return 'Please sign in again.';
    if (status >= 500) return 'The server has a problem. Please try again later.';
    try {
      final said = (jsonDecode(text) as Map)['detail'];
      if (said is String && said.toLowerCase().contains('choose the dealership to work in')) {
        return 'First choose one dealership: open More and tap "All dealerships".';
      }
      if (said is String && said.trim().isNotEmpty) {
        final plain = said.replaceAll(_id, '').trim();
        return plain[0].toUpperCase() + plain.substring(1);
      }
    } on Exception {
      // Not an answer we know. The line below says enough.
    }
    return 'The server did not accept this.';
  }

  /// Puts a file in the store and gives back its key.
  Future<String> upload(String category, String type, Uint8List bytes) =>
      sendFile('/media/presign-upload', {'category': category, 'contentType': type},
          type, bytes);

  @override
  Future<String> sendFile(
      String at, Json ask, String type, Uint8List bytes) async {
    final place = await post(at, ask);
    final http.Response answer;
    try {
      answer = await _client
          .put(Uri.parse(place['uploadUrl'] as String),
              headers: {'content-type': type}, body: bytes)
          .timeout(const Duration(minutes: 2));
    } on Exception {
      throw const ApiProblem('The file did not go through. Please try again.');
    }
    if (answer.statusCode >= 300) {
      throw const ApiProblem('The file did not go through. Please try again.');
    }
    return place['objectKey'] as String;
  }

  /// Where this phone gets its messages, for the person signed in.
  Future<void> messagesTo(String phone) =>
      _send('POST', '/notifications/devices', {'token': phone, 'platform': 'android'});
  Future<void> noMessagesTo(String phone) =>
      _send('DELETE', '/notifications/devices', {'token': phone});

  void close() => _client.close();
}
