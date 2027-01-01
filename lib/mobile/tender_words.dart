import 'store.dart';

/// Reads a line of a tender sheet the way the website does: which state the
/// work is in, who gave it, and whether the builder is a customer already.

const _home = [
  'jharkhand', 'bokaro', 'chatra', 'deoghar', 'dhanbad', 'dumka', 'singhbhum', 'garhwa',
  'giridih', 'godda', 'gumla', 'hazaribagh', 'jamtara', 'khunti', 'koderma', 'latehar',
  'lohardaga', 'pakur', 'palamu', 'ramgarh', 'ranchi', 'sahibganj', 'seraikela', 'simdega',
  'jamshedpur',
];
const _others = [
  'west bengal', 'odisha', 'orissa', 'uttar pradesh', 'chhattisgarh', 'madhya pradesh',
  'haryana', 'assam', 'maharashtra', 'rajasthan', 'gujarat', 'punjab', 'karnataka',
  'telangana', 'andhra pradesh', 'tamil nadu', 'kerala', 'uttarakhand', 'himachal', 'delhi',
];

const tenderStates = ['Jharkhand', 'Bihar', 'Other states', 'Not stated'];

String tenderState(Json line) {
  final text = [for (final k in const ['division', 'location', 'description']) textOf(line[k])]
      .join(' ').toLowerCase();
  bool says(String word) => RegExp('\\b$word\\b').hasMatch(text);
  return _home.any(says) ? tenderStates[0]
      : says('bihar') ? tenderStates[1] : _others.any(says) ? tenderStates[2] : tenderStates[3];
}

/// Hiralal may sell in Jharkhand only.
bool outsideArea(Json line) => const ['Bihar', 'Other states'].contains(tenderState(line));

const _short = {
  'nhai': 'National Highways Authority of India', 'aai': 'Airports Authority of India',
  'ccl': 'Central Coalfields Ltd.', 'bccl': 'Bharat Coking Coal Ltd.',
  'ecl': 'Eastern Coalfields Ltd.', 'sail': 'Steel Authority of India Ltd.',
  'rcd': 'Road Construction Department, Jharkhand',
};

/// The office that gave the work. Empty when the sheet has a place there.
String tenderOffice(Json line) {
  final said = textOf(line['division']).trim(), low = said.toLowerCase();
  return _home.contains(low) || low == 'bihar' || _others.contains(low) ? '' : _short[low] ?? said;
}

/// "ROAD" and "road" are the same kind of work.
String tenderWork(Json line) => textOf(line['project']).trim().toLowerCase().replaceAllMapped(
    RegExp(r'\b\w'), (m) => m[0]!.toUpperCase());

const tenderValues = ['Under 1 Cr', '1 to 5 Cr', '5 to 20 Cr', 'Over 20 Cr'];
String tenderValue(Json line) {
  if (textOf(line['order_value_cr']).isEmpty) return '';
  final cr = numOf(line['order_value_cr']);
  return tenderValues[cr < 1 ? 0 : cr <= 5 ? 1 : cr <= 20 ? 2 : 3];
}

String _bare(Object? name) => textOf(name).toLowerCase()
    .replaceAll(RegExp(r'\b(ltd|limited|pvt|private|m/s)\b'), '').replaceAll(RegExp('[^a-z0-9]'), '');
String _digits(Object? phone) => textOf(phone).replaceAll(RegExp(r'\D'), '');

/// Says of a line whether its builder is in [customers] already.
bool Function(Json) knownIn(List<Json> customers) {
  final names = {for (final c in customers) _bare(c['name'])}..remove('');
  final phones = {for (final c in customers) _digits(c['contactNo'])}
    ..removeWhere((p) => p.length < 10);
  return (line) {
    final name = _bare(line['awardee']);
    return names.contains(name) || phones.contains(_digits(line['contact_no'])) ||
        name.length >= 4 && names.any((n) => n.length >= 4 && (n.contains(name) || name.contains(n)));
  };
}

/// Many sheets have a phone number or a person's name under Email. Null when
/// something else is wrong with the line too.
Json? emailPutRight(Json row, Json line) {
  final wrong = rowsOf(row['issues']);
  if (wrong.isEmpty || wrong.any((i) => i['field'] != 'email')) return null;
  final parts = textOf(wrong.first['value'] ?? line['email']).split('\n').map((l) => l.trim())
      .where((l) => l.isNotEmpty && !RegExp('fax', caseSensitive: false).hasMatch(l)).toList();
  final phones = [
    for (final l in parts)
      for (final m in RegExp(r'\d[\d\s\-()/,]*\d').allMatches(l))
        if (_digits(m[0]).length >= 10) m[0]!.replaceAll(RegExp('[()]'), '').trim(),
  ];
  final name = parts.where((l) => l.length > 3 &&
      !RegExp(r'\d|@').hasMatch(l) && !RegExp('^(tel|phone|mob)', caseSensitive: false).hasMatch(l))
      .firstOrNull;
  final had = _digits(line['contact_no']).length >= 10 ? textOf(line['contact_no']) : '';
  final more = phones.where((p) => !_digits(had).contains(_digits(p)));
  final person = textOf(line['contact_person']);
  final moved = RegExp(r'[^\s,;]+@[^\s,;]+\.[a-z]{2,}', caseSensitive: false).firstMatch(person)?[0];
  return {
    'email': moved ?? '',
    if (more.isNotEmpty) 'contact_no': [if (had.isNotEmpty) had, ...more].join(' / '),
    if (moved != null) 'contact_person': name ?? '' else if (name != null && person.isEmpty) 'contact_person': name,
  };
}
