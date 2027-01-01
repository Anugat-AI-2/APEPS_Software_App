import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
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

/// The address of a point, from the same map the website asks. Only the point
/// is sent. Null when the map has nothing there or does not answer.
Future<SitePlace?> addressAt(double latitude, double longitude, {http.Client? web}) async {
  final client = web ?? http.Client();
  final Map<String, dynamic> found;
  try {
    final answer = await client
        .get(Uri.https('nominatim.openstreetmap.org', '/reverse', {
          'format': 'jsonv2', 'zoom': '18', 'addressdetails': '1', 'accept-language': 'en',
          'lat': '$latitude', 'lon': '$longitude',
        }), headers: kIsWeb ? null : const {'User-Agent': 'phone-app/1.0'})
        .timeout(const Duration(seconds: 12));
    found = jsonDecode(utf8.decode(answer.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    return null;
  } finally {
    if (web == null) client.close();
  }
  if (textOf(found['display_name']).isEmpty) return null;
  final a = found['address'] as Map? ?? const {};
  String first(List<String> names) =>
      names.map((n) => textOf(a[n])).firstWhere((t) => t.isNotEmpty, orElse: () => '');
  if (first(['state']) != 'Jharkhand') {
    throw const ApiProblem('That point is outside Jharkhand. Check the numbers.');
  }
  final pin = first(['postcode']).replaceAll(' ', '');
  return SitePlace(
      textOf(found['display_name']).replaceFirst(RegExp(r',\s*India$'), ''), latitude, longitude,
      street: [textOf(a['house_number']), textOf(a['road'])].where((t) => t.isNotEmpty).join(' '),
      area: first(['neighbourhood', 'suburb', 'hamlet', 'village']),
      town: first(['city', 'town', 'village']),
      district: first(['state_district', 'county'])
          .replaceFirst(RegExp(r'\s+district$', caseSensitive: false), ''),
      pin: RegExp(r'^\d{6}$').hasMatch(pin) ? pin : '');
}

/// "23.3441, 85.3096" as latitude and longitude inside India.
(double, double)? pointIn(String text) {
  final m = RegExp(r'^\s*(\d{1,2}(?:\.\d+)?)\s*[, ]\s*(\d{1,3}(?:\.\d+)?)\s*$').firstMatch(text);
  if (m == null) return null;
  final lat = double.parse(m[1]!), lon = double.parse(m[2]!);
  return lat >= 6 && lat <= 37 && lon >= 68 && lon <= 98 ? (lat, lon) : null;
}
