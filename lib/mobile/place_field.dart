import 'package:flutter/material.dart';

import 'compact.dart';
import 'components.dart';
import 'job_widgets.dart';
import 'kit.dart';
import 'live/places.dart' show pointIn;
import 'sample_data.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the site is on the map: from the phone while standing there, or by
/// looking for it. Visits count only near this point.
Future<SitePlace?> pickPlace(BuildContext context) => showModalBottomSheet<SitePlace>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _PlaceSheet());

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet();
  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  final _words = TextEditingController(), _point = TextEditingController();
  List<SitePlace>? _found;
  String? _wrong;
  bool _busy = false;

  @override
  void dispose() {
    _words.dispose();
    _point.dispose();
    super.dispose();
  }

  Future<void> _do(Future<void> Function(SampleModel) work) async {
    setState(() {
      _busy = true;
      _wrong = null;
    });
    try {
      await work(SampleScope.of(context));
    } on ApiProblem catch (e) {
      _wrong = e.text;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _search() => _words.text.trim().length < 3
      ? Future.value()
      : _do((m) async => _found = await m.findPlaces(_words.text.trim()));

  Future<void> _fromNumbers() {
    final at = pointIn(_point.text);
    if (at == null) {
      setState(() => _wrong = 'Write two numbers with a comma, like 23.3441, 85.3096.');
      return Future.value();
    }
    return _do((m) async {
      final place = await m.placeAt(at.$1, at.$2);
      if (mounted) Navigator.of(context).pop(place);
    });
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Parts([
        const Text('Where is the site?', style: AppText.pageTitle),
        const SizedBox(height: 4),
        const Text('Visits count only near this point, so choose the site and not the office.',
            style: AppText.body),
        const SizedBox(height: 14),
        PrimaryButton('I am at the site now',
            icon: Icons.my_location_rounded,
            onPressed: _busy
                ? null
                : () => _do((m) async {
                      final here = await m.hereNow();
                      if (mounted) Navigator.of(this.context).pop(here);
                    })),
        const SizedBox(height: 16),
        LabelField('Or look for it', _words, hint: 'Village, road or landmark',
            onChanged: () => setState(() {})),
        SmallButton('Search the map', soft: true,
            onPressed: () => _busy ? null : _search()),
        const SizedBox(height: 16),
        LabelField('Or write the GPS numbers', _point, hint: '23.3441, 85.3096',
            onChanged: () => setState(() {})),
        SmallButton('Use these numbers', soft: true,
            onPressed: () => _busy ? null : _fromNumbers()),
        const SizedBox(height: 12),
        if (_busy) const Center(child: CircularProgressIndicator()),
        if (_wrong case final wrong?) Notice(Icons.error_outline_rounded, wrong, tone: Tone.red),
        if (!_busy && found != null)
          if (found.isEmpty)
            const Nothing('Not found in Jharkhand', 'Try the nearest village or road',
                icon: Icons.location_off_outlined)
          else
            RowGroup(indent: 66, children: [
              for (final p in found)
                LinkRow(Icons.place_outlined, p.name.split(', ').first,
                    [p.name.split(', ').skip(1).join(', '), p.pin]
                        .where((x) => x.isNotEmpty).join(', '),
                    onTap: () => Navigator.of(context).pop(p)),
            ]),
      ]),
    );
  }
}
