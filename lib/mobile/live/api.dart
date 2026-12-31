import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Something the server refused or that never reached it, in words to show.
class ApiProblem implements Exception {
  const ApiProblem(this.text, [this.status = 0]);
  final String text;
  final int status;
  @override
  String toString() => text;
}

/// Talks to the APEPS server.
class Api {
  Api(this.server, {http.Client? client}) : _client = client ?? http.Client();
  final String server;
  final http.Client _client;
  static const _wait = Duration(seconds: 25);
  static const noConnection =
      'No connection to the server. Check the internet and try again.';

  /// Says who is asking. Changes when somebody else signs in.
  Map<String, String> signIn = const {};

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Map<String, Object?> body = const {}]) =>
      _send('POST', path, body);
  Future<dynamic> patch(String path, Map<String, Object?> body) =>
      _send('PATCH', path, body);

  Future<dynamic> _send(String method, String path,
      [Map<String, Object?>? body]) async {
    final ask = http.Request(method, Uri.parse('$server$path'))
      ..headers.addAll(signIn);
    if (body != null) {
      ask
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode({
          for (final e in body.entries)
            if (e.value != null) e.key: e.value,
        });
    }
    final http.Response answer;
    try {
      answer = await http.Response.fromStream(await _client.send(ask).timeout(_wait))
          .timeout(_wait);
    } on Exception {
      throw const ApiProblem(noConnection);
    }
    final text = utf8.decode(answer.bodyBytes);
    if (answer.statusCode < 300) return text.isEmpty ? null : jsonDecode(text);
    throw ApiProblem(_why(answer.statusCode, text), answer.statusCode);
  }

  static final _id = RegExp(r"\s*'?[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}'?");

  static String _why(int status, String text) {
    if (status == 401) return 'Please sign in again.';
    if (status >= 500) return 'The server has a problem. Please try again later.';
    try {
      final said = (jsonDecode(text) as Map)['detail'];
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
  Future<String> upload(String category, String type, Uint8List bytes) async {
    final place = await post(
        '/media/presign-upload', {'category': category, 'contentType': type});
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

  void close() => _client.close();
}
