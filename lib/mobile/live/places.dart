import 'dart:convert';

import 'package:http/http.dart' as http;

import '../sample_data.dart';
import '../store.dart';

/// Looks a place up on OpenStreetMap, the same search the website uses. Only
/// what was typed is sent.
Future<List<SitePlace>> findOnMap(String words, {http.Client? web}) async {
  final client = web ?? http.Client();
  try {
    final answer = await client
        .get(Uri.https('photon.komoot.io', '/api/', {
          'q': words, 'limit': '8', 'lang': 'en',
          // Jharkhand and a little around it.
          'bbox': '83.2,21.8,88.1,25.5',
        }))
        .timeout(const Duration(seconds: 12));
    if (answer.statusCode != 200) throw const FormatException();
    final found = jsonDecode(utf8.decode(answer.bodyBytes))['features'] as List;
    return [
      for (final f in found)
        if (f['properties'] case final Map p when p['state'] == 'Jharkhand')
          SitePlace(
              [for (final k in ['name', 'street', 'district', 'city', 'county'])
                if (textOf(p[k]).isNotEmpty) '${p[k]}'].toSet().join(', '),
              (f['geometry']['coordinates'][1] as num).toDouble(),
              (f['geometry']['coordinates'][0] as num).toDouble(),
              town: textOf(p['city'] ?? p['name']),
              district: textOf(p['county']).replaceFirst(RegExp(r' [Dd]istrict$'), ''),
              pin: textOf(p['postcode'])),
    ];
  } catch (_) {
    throw const ApiProblem('The map search did not answer. Try again, or use '
        '"I am at the site now" when you are there.');
  } finally {
    if (web == null) client.close();
  }
}
