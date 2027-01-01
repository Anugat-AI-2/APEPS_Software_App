import 'dart:async';

import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../place_field.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Where the company sells.
const districts = [
  'Bokaro', 'Chatra', 'Deoghar', 'Dhanbad', 'Dumka', 'East Singhbhum', 'Garhwa',
  'Giridih', 'Godda', 'Gumla', 'Hazaribagh', 'Jamtara', 'Khunti', 'Koderma',
  'Latehar', 'Lohardaga', 'Pakur', 'Palamu', 'Ramgarh', 'Ranchi', 'Sahibganj',
  'Seraikela Kharsawan', 'Simdega', 'West Singhbhum',
];

/// The same pattern the server checks.
final _gstin = RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');

String? _known(String district) => districts
    .where((d) => d.toLowerCase() == district.toLowerCase())
    .firstOrNull;

Future<Choice<String>?> pickDistrict(BuildContext context) => pickOne(
    context, 'Which district?', [for (final d in districts) Choice(d, d)]);

/// A Sales Manager, by asking who is on the team.
Future<Choice<String>?> pickSeller(BuildContext context,
    {String title = 'Who will work on it?', String? but}) async {
  final model = SampleScope.of(context);
  List<Json> people;
  try {
    people = rowsOf(await model.store.get('/sales/team-users'));
  } on ApiProblem catch (e) {
    if (context.mounted) showNote(context, e.text);
    return null;
  }
  if (!context.mounted) return null;
  return pickOne(context, title, [
    for (final p in people)
      if (p['role'] == 'sales_manager' && p['isActive'] != false && p['name'] != but)
        Choice('${p['id']}', '${p['name']}', textOf(p['location'])),
  ]);
}

/// The same form, filled in with what the server has.
class EditLeadPage extends StatelessWidget {
  const EditLeadPage(this.lead, {super.key});
  final Lead lead;
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Change the details',
      load: (s) => s.get('/sales/leads/${Uri.encodeComponent(lead.id)}'),
      builder: (context, old) => AddLeadPage(lead: lead, old: old as Json));
}

/// A new customer who wants a machine, or with [old] one that is already here.
class AddLeadPage extends StatefulWidget {
  const AddLeadPage({super.key, this.lead, this.old});
  final Lead? lead;
  final Json? old;
  @override
  State<AddLeadPage> createState() => _AddLeadPageState();
}

class _AddLeadPageState extends State<AddLeadPage> {
  final _name = TextEditingController(), _person = TextEditingController(),
      _phone = TextEditingController(), _gst = TextEditingController(),
      _address = TextEditingController(), _town = TextEditingController(),
      _pin = TextEditingController(), _value = TextEditingController(),
      _need = TextEditingController(), _area = TextEditingController(),
      _landmark = TextEditingController();

  /// Set when they bought from us before: how many machines.
  int? _bought;
  Timer? _asking;
  final Map<String, int> _machines = {};
  String? _district;
  SitePlace? _place;
  Choice<String>? _seller;
  bool _competitor = false, _tried = false;
  Json? get _old => widget.old;

  @override
  void initState() {
    super.initState();
    final old = _old;
    if (old == null) return;
    for (final (box, key) in _words) {
      box.text = textOf(old[key]);
    }
    if (old['title'] != old['customerName']) _need.text = textOf(old['title']);
    final worth = (numOf(old['estimatedValue']) * 1e7).round();
    if (worth > 0) _value.text = groupDigits('$worth');
    _district = old['district'] as String?;
    _competitor = old['customerKind'] == 'competitor';
    _machines.addAll(_before);
  }

  List<(TextEditingController, String)> get _words => [
        (_name, 'customerName'), (_person, 'contactPerson'), (_phone, 'contactNo'),
        (_address, 'addressLine'), (_area, 'area'), (_landmark, 'landmark'),
        (_town, 'town'), (_pin, 'pincode'),
      ];

  /// New customer or another brand: the GM can fix the answer for good.
  late bool _locked = _old?['customerKindLocked'] == true;
  bool get _mayLock => SampleScope.of(context).may('sales.read_all_leads');

  /// The machines as they were, by name.
  late final Map<String, int> _before = {
    for (final w in widget.lead?.wants ?? const <QuoteLine>[]) w.model: w.count,
  };
  bool get _sameMachines =>
      _before.length == _machines.length &&
      _before.entries.every((e) => _machines[e.key] == e.value);

  /// An old lead may have no town or PIN code. Then neither is asked for,
  /// until somebody starts to fill in the address.
  bool get _needsAddress =>
      _old == null || [_address, _town, _pin].any((b) => b.text.trim().isNotEmpty);

  @override
  void dispose() {
    _asking?.cancel();
    for (final c in [_name, _person, _phone, _gst, _address, _town, _pin, _value,
        _need, _area, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Asks the server once the typing stops. No answer is no reason to stop.
  void _nameTyped() {
    setState(() => _bought = null);
    _asking?.cancel();
    final name = _name.text.trim();
    if (_old != null || name.length < 3) return;
    _asking = Timer(const Duration(milliseconds: 500), () async {
      try {
        final said = await SampleScope.of(context).store
            .get('/sales/leads/classify?name=${Uri.encodeQueryComponent(name)}') as Json;
        if (mounted && name == _name.text.trim() && said['kind'] == 'existing') {
          setState(() => _bought = numOf(said['purchases']).toInt());
        }
      } on ApiProblem {
        // The lead can be saved without it.
      }
    });
  }

  String? _wrong(bool bad, String text) => _tried && bad ? text : null;
  bool get _badPhone => _phone.text.replaceAll(RegExp(r'\D'), '').length != 10;
  bool get _badPin => !RegExp(r'^\d{6}$').hasMatch(_pin.text);

  Future<void> _save() async {
    final model = SampleScope.of(context), sells = model.role.visits;
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty || _person.text.trim().isEmpty || _badPhone ||
        _district == null || _machines.isEmpty ||
        (_needsAddress && (_town.text.trim().isEmpty || _badPin)) ||
        (_old == null &&
            (!_gstin.hasMatch(_gst.text) || _place == null || (!sells && _seller == null)))) {
      return showNote(context, 'Please fill in the boxes marked in red.');
    }
    if (_old != null) return _saveChanges();
    final list = model.prices, ids = await _machineIds(model.store);
    if (!mounted || ids == null) return;
    final worth = moneyIn(_value) ??
        _machines.entries.fold<int>(0, (s, m) => s + m.value * (list[m.key] ?? 0));
    await send(context, close: true, done: '${_name.text.trim()} is added',
        (s) => s.post('/sales/leads', {
              'title': _need.text.trim().isEmpty ? _name.text.trim() : _need.text.trim(),
              'customerName': _name.text.trim(),
              'contactPerson': _person.text.trim(),
              'contactNo': _phone.text.replaceAll(RegExp(r'\D'), ''),
              'gstin': _gst.text,
              for (final (box, key) in [(_address, 'addressLine'), (_area, 'area'), (_landmark, 'landmark')])
                if (box.text.trim().isNotEmpty) key: box.text.trim(),
              'town': _town.text.trim(),
              'district': _district,
              'pincode': _pin.text,
              'latitude': _place!.latitude,
              'longitude': _place!.longitude,
              'machines': [
                for (final m in _machines.entries)
                  {'modelId': ids[m.key], 'quantity': m.value, 'expectedPrice': list[m.key]},
              ],
              'customerKind': _competitor ? 'competitor' : 'new',
              'estimatedValue': worth / 1e7,
              'assignedTo': _seller?.value,
            }));
  }

  /// Sends only what is different, so nobody else's change is undone.
  Future<void> _saveChanges() async {
    final model = SampleScope.of(context), old = _old!;
    final now = <String, dynamic>{
      for (final (box, key) in _words)
        if (box.text.trim() != textOf(old[key]))
          key: key == 'contactNo' ? box.text.replaceAll(RegExp(r'\D'), '') : box.text.trim(),
    };
    final need = _need.text.trim().isEmpty ? _name.text.trim() : _need.text.trim();
    if (need != textOf(old['title'])) now['title'] = need;
    if (_district != old['district']) now['district'] = _district;
    if (_place case final p?) {
      now['latitude'] = p.latitude;
      now['longitude'] = p.longitude;
    }
    if (_competitor != (old['customerKind'] == 'competitor')) {
      now['customerKind'] = _competitor ? 'competitor' : 'new';
    }
    if (_locked != (old['customerKindLocked'] == true)) now['customerKindLocked'] = _locked;
    var worth = moneyIn(_value);
    if (!_sameMachines) {
      final ids = await _machineIds(model.store);
      if (!mounted || ids == null) return;
      final had = rowsOf(old['machines']);
      final first = {
        for (final (i, w) in (widget.lead?.wants ?? const <QuoteLine>[]).indexed)
          if (i < had.length) w.model: had[i],
      };
      now['machines'] = [
        for (final m in _machines.entries)
          {
            'modelId': first[m.key]?['modelId'] ?? ids[m.key],
            'quantity': m.value,
            'expectedPrice': first[m.key]?['expectedPrice'] ?? model.prices[m.key],
          },
      ];
      worth ??= (now['machines'] as List).fold<int>(
          0, (s, m) => s + (m['quantity'] as int) * numOf(m['expectedPrice']).round());
    }
    if (worth != null && worth != (numOf(old['estimatedValue']) * 1e7).round()) {
      now['estimatedValue'] = worth / 1e7;
    }
    if (now.isEmpty) return Navigator.of(context).pop();
    await send(context, close: true, done: 'Changes saved',
        (s) => s.patch('/sales/leads/${Uri.encodeComponent(widget.lead!.id)}', now));
  }

  Future<Map<String, String>?> _machineIds(Store store) async {
    try {
      return {
        for (final p in rowsOf(await store.get('/sales/products')))
          '${p['name']}': '${p['id']}',
      };
    } on ApiProblem catch (e) {
      if (mounted) showNote(context, e.text);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    void again() => setState(() {});
    return JobPage(
      title: _old == null ? 'Add a lead' : 'Change the details',
      actions: [
        PrimaryButton(_old == null ? 'Save lead' : 'Save changes', icon: Icons.check_rounded, onPressed: _save),
      ],
      children: [
        const GroupTitle('Customer'),
        LabelField('Company name', _name, onChanged: _nameTyped,
            error: _wrong(_name.text.trim().isEmpty, 'Write the company name.')),
        if (_old == null && model.leads.any((l) =>
            l.step != LeadStep.won &&
            l.customer.toLowerCase() == _name.text.trim().toLowerCase()))
          const Notice(Icons.info_outline_rounded,
              'They already have an open lead. Add one more only for a new order.',
              tone: Tone.amber)
        else if (_bought case final n?)
          Notice(Icons.verified_rounded,
              n > 0 ? 'They already bought $n ${n == 1 ? 'machine' : 'machines'} from us.'
                  : 'They are already our customer.',
              tone: Tone.green),
        LabelField('Who do you speak to?', _person, onChanged: again,
            error: _wrong(_person.text.trim().isEmpty, 'Write a name.')),
        LabelField('Phone number', _phone, number: true, onChanged: again,
            error: _wrong(_badPhone, 'A phone number has 10 digits.')),
        if (_old == null) LabelField('GST number', _gst, capitals: true, onChanged: again,
            hint: '20ABCDE1234F1Z5',
            error: _wrong(!_gstin.hasMatch(_gst.text),
                'It has 15 letters and numbers, like 20ABCDE1234F1Z5.')),
        if (_old?['customerKind'] == 'existing')
          const Text('This company bought from us before.', style: AppText.body)
        else if (_locked && !_mayLock)
          Text('${_competitor ? 'Uses another brand' : 'New customer'}. Your GM has fixed this.',
              style: AppText.body)
        else ...[
          PillRow(const ['New customer', 'Uses another brand'],
              selected: _competitor ? 'Uses another brand' : 'New customer',
              onTap: (v) => setState(() => _competitor = v != 'New customer')),
          if (_old != null && _mayLock)
            SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: const Text('Only the GM may change this', style: AppText.row),
                value: _locked,
                onChanged: (on) => setState(() => _locked = on)),
        ],
        const SizedBox(height: 10),
        const GroupTitle('Where is the site?'),
        PickField('Place on the map',
            _place?.name ?? (_old?['latitude'] == null ? null : 'Saved. Tap to change it'), icon: Icons.map_outlined,
            error: _wrong(_old == null && _place == null, 'Show where the site is.'),
            onTap: () async {
              final p = await pickPlace(context);
              if (p == null) return;
              setState(() {
                _place = p;
                if (p.street.isNotEmpty) _address.text = p.street;
                if (p.area.isNotEmpty) _area.text = p.area;
                if (p.town.isNotEmpty) _town.text = p.town;
                if (p.pin.isNotEmpty) _pin.text = p.pin;
                _district = _known(p.district) ?? _district;
              });
            }),
        LabelField('Building or street (optional)', _address),
        LabelField('Area (optional)', _area),
        LabelField('Landmark (optional)', _landmark, hint: 'Near the bus stand'),
        LabelField('Town or village', _town, onChanged: again,
            error: _wrong(_needsAddress && _town.text.trim().isEmpty, 'Write the town.')),
        PickField('District', _district,
            error: _wrong(_district == null, 'Choose the district.'),
            onTap: () async {
              final d = await pickDistrict(context);
              if (d != null) setState(() => _district = d.value);
            }),
        LabelField('PIN code', _pin, number: true, onChanged: again,
            error: _wrong(_needsAddress && _badPin, 'A PIN code has 6 digits.')),
        const GroupTitle('What do they need?'),
        LabelField('In a few words (optional)', _need, hint: 'Mixers for the new bypass road'),
        const GroupTitle('Which machines?'),
        if (_wrong(_machines.isEmpty, 'Choose at least one machine.') case final w?)
          Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(w, style: AppText.meta.copyWith(color: AppColors.red))),
        RowGroup(children: [
          for (final name in {...model.prices.keys, ..._before.keys})
            CompactRow(
              leading: const IconTile(Icons.precision_manufacturing_outlined, size: 40),
              title: name,
              text: model.prices[name] == null
                  ? 'Not sold now' : '${shortRupees(model.prices[name]!)} each',
              trailing: CountStep(_machines[name] ?? 0,
                  name: name,
                  onChanged: (n) => setState(() {
                        n == 0 ? _machines.remove(name) : _machines[name] = n;
                        // The old worth was for the old machines.
                        if (_old != null) _value.clear();
                      }))),
        ]),
        const SizedBox(height: 14),
        LabelField('What is the whole order worth? (optional)', _value, money: true,
            help: 'Leave it empty to use the price list.'),
        if (_old == null && !model.role.visits)
          PickField('Sales Manager', _seller?.title,
              error: _wrong(_seller == null, 'Choose who will work on it.'),
              onTap: () async {
                final s = await pickSeller(context);
                if (s != null) setState(() => _seller = s);
              }),
      ],
    );
  }
}

// ---- Tenders ----

/// Government work somebody has won. Each can become a lead.
class TendersPage extends StatefulWidget {
  const TendersPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<TendersPage> createState() => _TendersPageState();
}

class _TendersPageState extends State<TendersPage> {
  int _part = 0;
  String _query = '';
  final _picked = <String, String>{};
  static const _sizes = [
    'Under ₹5 Cr', '₹5 to 25 Cr', '₹25 to 50 Cr', 'Over ₹50 Cr', 'No value yet'];
  static final _by = [
    Sieve<Json>('Kind of work', (t) => [
          textOf(t['project']).trim().isEmpty ? 'Other' : textOf(t['project']).trim(),
        ]),
    Sieve<Json>('Order size', (t) {
      final cr = numOf(t['order_value_cr']);
      return [_sizes[cr <= 0 ? 4 : cr < 5 ? 0 : cr < 25 ? 1 : cr < 50 ? 2 : 3]];
    }, order: _sizes),
  ];
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Tenders',
        subtitle: 'Builders who won new work',
        onHelp: widget.onHelp,
        footer: PrimaryButton('Add a tender',
            icon: Icons.add_rounded, onPressed: () => open(context, const _AddTender())),
        children: [
          SearchField(
              hint: 'Find a builder or place', onChanged: (q) => setState(() => _query = q)),
          const SizedBox(height: 10),
          Loaded(
              load: (s) async => rowsOf(await s.get('/sales/tenders?limit=200')),
              builder: (context, all) {
                final free = all.where((t) => t['lead_id'] == null).toList();
                final parts = [
                  free,
                  free.where((t) => t['is_existing_customer'] == true).toList(),
                  all.where((t) => t['lead_id'] != null).toList(),
                ];
                final found = parts[_part]
                    .where((t) => Sieves.lets(t, _by, _picked))
                    .where((t) => '${t['title']} ${t['awardee']} ${t['location']}'
                        .toLowerCase()
                        .contains(_query))
                    .toList();
                return Parts([
                  Segments([
                    ('To give out', parts[0].length),
                    ('Our customers', parts[1].length),
                    ('Given', parts[2].length),
                  ], index: _part, onTap: (i) => setState(() => _part = i)),
                  const SizedBox(height: 10),
                  Sieves<Json>(parts[_part], _by, picked: _picked,
                      onChanged: () => setState(() {})),
                  const SizedBox(height: 10),
                  if (found.isEmpty)
                    const Nothing('No tenders here', 'New ones will show up here',
                        icon: Icons.public_off_rounded)
                  else
                    RowGroup(indent: 66, children: [
                      for (final t in found)
                        LinkRow(
                            Icons.public_rounded,
                            '${t['awardee']}',
                            [
                              if (numOf(t['order_value_cr']) > 0)
                                shortRupees(numOf(t['order_value_cr']) * 1e7),
                              '${t['title'] ?? 'No title'}',
                              if (t['lead_assigned_to'] != null && t['lead_id'] != null) 'given out',
                            ].join(', '),
                            tone: t['is_existing_customer'] == true ? Tone.green : Tone.blue,
                            onTap: () => open(context, _TenderPage(t))),
                    ]),
                ]);
              }),
        ],
      );
}

class _TenderPage extends StatefulWidget {
  const _TenderPage(this.tender);
  final Json tender;
  @override
  State<_TenderPage> createState() => _TenderPageState();
}

class _TenderPageState extends State<_TenderPage> {
  late final _town = TextEditingController(
      text: textOf(widget.tender['location']).split(',').first);
  final _pin = TextEditingController();
  late String? _district = districts
      .where((d) => textOf(widget.tender['location']).toLowerCase().contains(d.toLowerCase()))
      .firstOrNull;
  Choice<String>? _seller;
  SitePlace? _place;
  bool _tried = false;

  @override
  void dispose() {
    _town.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _give() {
    setState(() => _tried = true);
    if (_seller == null || _place == null || _district == null || _town.text.trim().isEmpty || _pin.text.length != 6) {
      return showNote(context, 'Please fill in the boxes marked in red.');
    }
    send(context, close: true, done: 'Given to ${_seller!.title}',
        (s) => s.post('/sales/leads/assign', {
              'tenderId': widget.tender['id'],
              'assignedTo': _seller!.value,
              'district': _district,
              'town': _town.text.trim(),
              'pincode': _pin.text,
              'latitude': _place!.latitude,
              'longitude': _place!.longitude,
            }));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tender, given = t['lead_id'] != null;
    // The desk loads tenders; a manager with the right gives them out.
    final may = SampleScope.of(context).may('sales.assign_lead') && !given;
    return JobPage(
      title: 'Tender',
      actions: [
        if (may) PrimaryButton('Give it out', icon: Icons.send_rounded, onPressed: _give),
        if (SampleScope.of(context).may('sales.manage_tenders'))
          QuietButton('Change the details', () => open(context, _AddTender(t))),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text('${t['awardee']}', style: AppText.pageTitle)),
        if (t['is_existing_customer'] == true)
          const Notice(Icons.verified_rounded, 'They already bought from us.',
              tone: Tone.green),
        FactCard([
          ('Work', textOf(t['title'])),
          ('Kind of work', t['project'] == t['title'] ? '' : textOf(t['project'])),
          ('Office', textOf(t['division'])),
          ('Value', numOf(t['order_value_cr']) == 0
              ? '' : shortRupees(numOf(t['order_value_cr']) * 1e7)),
          ('Place', textOf(t['location'])),
          ('Won on', plainDate(t['order_date'])),
          ('Speak to', textOf(t['contact_person'])),
        ]),
        if (t['is_existing_customer'] != true && t['matched_customer_id'] == null &&
            SampleScope.of(context).may('customers.manage_master')) ...[
          const SizedBox(height: 12),
          RowGroup(children: [
            LinkRow(Icons.apartment_rounded, 'Make them a customer', 'Adds them to the customer list',
                onTap: () => send(context, close: true, done: '${t['awardee']} is a customer now',
                    (s) => s.post('/sales/customers/from-tender', {'tenderId': t['id']}))),
          ]),
        ],
        if (textOf(t['contact_no']).isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            RoundAction(Icons.call_rounded, 'Call',
                onTap: () => callPerson(context, '${t['awardee']}', '${t['contact_no']}')),
            RoundAction(Icons.chat_rounded, 'WhatsApp',
                onTap: () => messagePerson(context, '${t['awardee']}', '${t['contact_no']}')),
          ]),
        ],
        if (given)
          const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Notice(Icons.check_circle_rounded, 'This is a lead now. See Leads.',
                  tone: Tone.blue)),
        if (may) ...[
          const GroupTitle('Give it to a Sales Manager'),
          PickField('Who?', _seller?.title,
              error: _tried && _seller == null ? 'Choose a person.' : null,
              onTap: () async {
                final s = await pickSeller(context);
                if (s != null) setState(() => _seller = s);
              }),
          PickField('Place on the map', _place?.name, icon: Icons.map_outlined,
              error: _tried && _place == null ? 'Show where the site is.' : null,
              onTap: () async {
                final p = await pickPlace(context);
                if (p == null) return;
                setState(() {
                  _place = p;
                  if (p.town.isNotEmpty) _town.text = p.town;
                  if (p.pin.isNotEmpty) _pin.text = p.pin;
                  _district = _known(p.district) ?? _district;
                });
              }),
          LabelField('Town or village', _town),
          PickField('District', _district,
              error: _tried && _district == null ? 'Choose the district.' : null,
              onTap: () async {
                final d = await pickDistrict(context);
                if (d != null) setState(() => _district = d.value);
              }),
          LabelField('PIN code', _pin, number: true, onChanged: () => setState(() {}),
              error: _tried && _pin.text.length != 6 ? 'A PIN code has 6 digits.' : null),
        ],
      ],
    );
  }
}

class _AddTender extends StatefulWidget {
  const _AddTender([this.old]);
  final Json? old;
  @override
  State<_AddTender> createState() => _AddTenderState();
}

class _AddTenderState extends State<_AddTender> {
  late final _boxes = {
    for (final k in ['awardee', 'title', 'project', 'division', 'location', 'order_value_cr',
      'contact_person', 'contact_no'])
      k: TextEditingController(text: textOf(widget.old?[k])),
  };

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _boxes['awardee']!.text.trim().isNotEmpty, pages = Navigator.of(context);
    Widget box(String key, String label, {bool number = false}) =>
        LabelField(label, _boxes[key]!, number: number, onChanged: () => setState(() {}));
    final old = widget.old;
    return JobPage(title: old == null ? 'Add a tender' : 'Change the tender', actions: [
      PrimaryButton(ready ? 'Save tender' : 'Write who won it',
          onPressed: !ready
              ? null
              : old != null
              ? () async {
                  final changes = {
                    for (final e in _boxes.entries)
                      if (e.value.text.trim() != textOf(old[e.key])) e.key: e.value.text.trim(),
                  };
                  // Back to the list: the page under this one shows the old words.
                  if (await send(context, close: true, done: 'Tender saved', (s) async {
                    if (changes.isNotEmpty) await s.patch('/sales/tenders/${old['id']}', changes);
                  })) {
                    pages.pop();
                  }
                }
              : () => send(context, close: true, done: 'Tender added',
                  (s) => s.post('/sales/tenders', {
                        for (final e in _boxes.entries)
                          if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
                      }))),
    ], children: [
      box('awardee', 'Which builder won it?'),
      box('title', 'What is the work?'),
      WorkKindField(_boxes['project']!, onChanged: () => setState(() {})),
      box('division', 'Which office gave it?'),
      box('location', 'Where?'),
      box('order_value_cr', 'Value in crore', number: true),
      box('contact_person', 'Who to speak to'),
      box('contact_no', 'Phone number', number: true),
    ]);
  }
}

// ---- Customers ----

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _query = '';
  String _kind = 'All';
  final _picked = <String, String>{};

  /// The quick choices of the website, in the same order.
  static final _kinds = <String, bool Function(Json)>{
    'All': (_) => true,
    'Repeat buyers': (c) => numOf(c['machines']) >= 2,
    'Bought this year': (c) =>
        textOf(c['lastInvoiceDate']).startsWith('${SampleModel.today.year}'),
    'New from leads': (c) => c['origin'] == 'from_lead',
    'No machine yet': (c) => numOf(c['machines']) == 0,
  };
  static final _by = [
    Sieve<Json>('District', (c) => [textOf(c['district'])]),
    Sieve<Json>('Machine', (c) => [for (final m in c['models'] as List? ?? const []) '$m']),
    Sieve<Json>('Last bought', (c) => [textOf(c['lastInvoiceDate']).split('-').first]),
    Sieve<Json>('Money spent', (c) => [moneyStep(numOf(c['totalAmount']))], order: moneySteps),
  ];
  Future<void> _fromTenders(BuildContext context) async {
    if (!await sure(context, 'Add customers from tenders?',
            'Every builder marked as our customer in the tenders is added to this list. '
                'Nobody is added twice.', 'Add them') ||
        !context.mounted) {
      return;
    }
    Json? said;
    final ok = await send(context, (s) async =>
        said = await s.post('/sales/customers/seed-from-tenders') as Json);
    if (!ok || !context.mounted) return;
    final n = numOf(said!['created']);
    showNote(context, n == 0
        ? 'Nobody new. They are all in the list already.'
        : '$n new ${n == 1 ? 'customer' : 'customers'} added');
  }

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Customers',
        subtitle: 'Everyone who bought from us',
        onHelp: widget.onHelp,
        footer: !SampleScope.of(context).may('customers.manage_master')
            ? null
            : PrimaryButton('Add a customer',
                icon: Icons.add_rounded, onPressed: () => open(context, const _AddCustomer())),
        children: [
          SearchField(
              hint: 'Find a customer, place or machine',
              onChanged: (q) => setState(() => _query = q)),
          const SizedBox(height: 10),
          if (SampleScope.of(context).may('customers.manage_master')) ...[
            RowGroup(children: [
              LinkRow(Icons.sync_rounded, 'Add customers from tenders',
                  'All tenders marked as our customer, at once', onTap: () => _fromTenders(context)),
            ]),
            const SizedBox(height: 10),
          ],
          Loaded(
              load: (s) async => rowsOf(await s.get('/sales/customer-directory')),
              builder: (context, all) {
                final found = all
                    .where(_kinds[_kind]!)
                    .where((c) => Sieves.lets(c, _by, _picked))
                    .where((c) => '${c['name']} ${c['district']} ${c['contactPerson']} ${c['models']}'
                        .toLowerCase()
                        .contains(_query))
                    .toList();
                num sum(String k) => all.fold(0, (s, c) => s + numOf(c[k]));
                return Parts([
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: SumRow('${all.length} customers, ${sum('machines')} machines',
                        shortRupees(sum('totalAmount'))),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(spacing: 8, children: [
                      for (final k in _kinds.entries)
                        if (all.where(k.value).length case final n when n > 0 || k.key == _kind)
                          ChoicePill('${k.key}  $n', selected: k.key == _kind,
                              onTap: () => setState(() => _kind = k.key)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Sieves<Json>(all, _by, picked: _picked, onChanged: () => setState(() {})),
                  const SizedBox(height: 10),
                  if (found.isEmpty)
                    const Nothing('No customers here', 'Try another word')
                  else
                    RowGroup(indent: 66, children: [
                      for (final c in found)
                        LinkRow(Icons.apartment_rounded, '${c['name']}',
                            [
                              if (textOf(c['district']).isNotEmpty) '${c['district']}',
                              numOf(c['machines']) == 0
                                  ? 'nothing bought yet'
                                  : '${c['machines']} bought, ${shortRupees(numOf(c['totalAmount']))}',
                            ].join(', '),
                            leading: Monogram('${c['name']}', size: 40),
                            onTap: () => open(context, _CustomerRecord(c))),
                    ]),
                ]);
              }),
        ],
      );
}

class _CustomerRecord extends StatelessWidget {
  const _CustomerRecord(this.customer);
  final Json customer;
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Customer',
      load: (s) => Future.wait([
            s.get('/sales/customer-directory'),
            s.get('/sales/customers/${Uri.encodeComponent('${customer['id']}')}'),
          ]),
      builder: (context, all) => _page(context, {
            ...rowsOf(all[0]).where((c) => c['id'] == customer['id']).firstOrNull ?? customer,
            'location': (all[1] as Json)['location'],
            'more': all[1],
          }));

  /// One customer comes with the names of the table, a list with those of the app.
  static Object? was(Json c, String key) => c[key] ??
      c[key.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')];

  Widget _page(BuildContext context, Json c) {
    final name = '${c['name']}', phone = c['contactNo'] as String?;
    String more(String key) => textOf(was(c['more'] as Json? ?? const {}, key));
    final worth = numOf(more('orderValueCr'));
    return JobPage(title: 'Customer', actions: [
      if (SampleScope.of(context).may('customers.manage_master'))
        QuietButton('Change the details', () => open(context, _EditCustomer(c))),
    ], children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
        child: Row(children: [
          Monogram(name, size: 54),
          const SizedBox(width: 14),
          Expanded(child: Text(name, style: AppText.pageTitle)),
        ]),
      ),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RoundAction(Icons.call_rounded, 'Call', onTap: () => callPerson(context, name, phone)),
        RoundAction(Icons.chat_rounded, 'WhatsApp',
            onTap: () => messagePerson(context, name, phone)),
        RoundAction(Icons.directions_rounded, 'Directions',
            onTap: () => showTheWay(context, '$name, ${textOf(c['location'] ?? c['district'])}')),
      ]),
      const SizedBox(height: 14),
      FactCard([
        ('Speak to', textOf(c['contactPerson'])),
        ('Place', textOf(c['location'])),
        ('Address', more('address')),
        ('District', c['district'] == c['location'] ? '' : textOf(c['district'])),
        ('Email', more('email')),
        ('Machines', '${c['machines']}'),
        ('Paid in all', numOf(c['totalAmount']) == 0 ? '' : rupees(numOf(c['totalAmount']))),
      ]),
      if ([for (final k in ['project', 'division', 'orderDate', 'totalKm', 'description']) more(k)]
              .any((t) => t.isNotEmpty) || worth > 0) ...[
        const GroupTitle('Their work'),
        FactCard([
          ('Kind of work', more('project')),
          ('Office', more('division')),
          ('Order value', worth > 0 ? shortRupees(worth * 1e7) : ''),
          ('Order date', more('orderDate').isEmpty ? '' : plainDate(more('orderDate'))),
          ('Length', more('totalKm').isEmpty ? '' : '${numOf(more('totalKm'))} km'),
          ('About the work', more('description')),
        ]),
      ],
      const GroupTitle('What they bought'),
      Loaded(
          load: (s) async => rowsOf(await s.get('/sales/customers/${c['id']}/sales')),
          builder: (context, bought) => PurchaseList(bought)),
    ]);
  }
}

/// Machines a customer bought, newest first.
class PurchaseList extends StatelessWidget {
  const PurchaseList(this.rows, {super.key});
  final List<Json> rows;
  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? const Nothing('Nothing bought yet', 'Orders will show up here',
          icon: Icons.receipt_long_outlined)
      : RowGroup(indent: 66, children: [
          for (final r in rows)
            CompactRow(
                leading: const IconTile(Icons.receipt_long_outlined, tone: Tone.green, size: 40),
                title: '${r['modelName'] ?? r['model'] ?? 'Machine'}',
                onTap: switch (SampleScope.of(context).leadHere(r['leadId'])) {
                  final lead? => () => openCustomer(context, lead),
                  null => null,
                },
                text: [
                  if (numOf(r['amount']) > 0) shortRupees(numOf(r['amount'])),
                  if (r['invoiceDate'] != null) plainDate(r['invoiceDate']),
                  if (r['invoiceNo'] != null) 'invoice ${r['invoiceNo']}',
                ].join(', ')),
        ]);
}

class _EditCustomer extends StatelessWidget {
  const _EditCustomer(this.customer);
  final Json customer;
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Change the details',
      load: (s) => s.get('/sales/customers/${Uri.encodeComponent('${customer['id']}')}'),
      builder: (context, old) => _AddCustomer(old as Json));
}

class _AddCustomer extends StatefulWidget {
  const _AddCustomer([this.old]);
  final Json? old;
  @override
  State<_AddCustomer> createState() => _AddCustomerState();
}

class _AddCustomerState extends State<_AddCustomer> {
  static const _words = ['name', 'contactPerson', 'contactNo', 'email', 'location', 'address',
      'project', 'division', 'orderValueCr', 'totalKm', 'description'];
  static const _numbers = {'orderValueCr', 'totalKm'};
  String _was(String key) => textOf(_CustomerRecord.was(widget.old ?? const {}, key));
  late final _boxes = {
    for (final k in _words)
      k: TextEditingController(text: _numbers.contains(k) && _was(k).isNotEmpty
          ? '${numOf(_was(k))}' : _was(k)),
  };
  late DateTime? _day = _was('orderDate').isEmpty ? null : dayOf(_was('orderDate'));

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Only what is different. An emptied box is sent as empty, so it is cleared.
  Json _changes() {
    Object? asSent(String k, String text) => text.isEmpty
        ? const Cleared() : _numbers.contains(k) ? num.tryParse(text) : text;
    final day = _day == null ? '' : isoDay(_day!);
    return {
      for (final e in _boxes.entries)
        if (_numbers.contains(e.key)
            ? num.tryParse(e.value.text) != num.tryParse(_was(e.key))
            : e.value.text.trim() != _was(e.key))
          e.key: asSent(e.key, e.value.text.trim()),
      if (day != (_was('orderDate').isEmpty ? '' : isoDay(dayOf(_was('orderDate')))))
        'orderDate': day.isEmpty ? const Cleared() : day,
    };
  }

  @override
  Widget build(BuildContext context) {
    final email = _boxes['email']!.text.trim();
    final named = _boxes['name']!.text.trim().isNotEmpty;
    final mail = email.isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(email);
    final figures = _numbers.every((k) =>
        _boxes[k]!.text.isEmpty || num.tryParse(_boxes[k]!.text) != null);
    final id = widget.old?['id'];
    void again() => setState(() {});
    Widget box(String key, String label, {String? hint, String? help, bool number = false,
            bool email = false, String? error, int lines = 1}) =>
        LabelField(label, _boxes[key]!, hint: hint, help: help, number: number, email: email,
            error: error, lines: lines, onChanged: again);
    return JobPage(title: id == null ? 'Add a customer' : 'Change the details', actions: [
      PrimaryButton(named ? 'Save customer' : 'Write the company name',
          onPressed: !named || !mail || !figures
              ? null
              : () => send(context, close: true,
                  done: id == null ? 'Customer added' : 'Changes saved', (s) async {
                  final now = _changes();
                  if (id == null) {
                    await s.post('/sales/customers', now);
                  } else if (now.isNotEmpty) {
                    await s.patch('/sales/customers/${Uri.encodeComponent('$id')}', now);
                  }
                })),
    ], children: [
      if (id == null) const Notice(Icons.info_outline_rounded,
          'Somebody who wants a machine now? Add a lead instead.', tone: Tone.blue),
      box('name', 'Company name'),
      box('contactPerson', 'Who to speak to'),
      box('contactNo', 'Phone number', number: true),
      box('email', 'Email', email: true,
          error: mail ? null : 'Write it like name@company.com.'),
      box('location', 'Town and district'),
      box('address', 'Full address', hint: 'Street, area and PIN code', lines: 2),
      const GroupTitle('Their work, if you know it'),
      WorkKindField(_boxes['project']!, onChanged: again),
      box('division', 'Which office gave it?'),
      box('orderValueCr', 'Order value in crore', number: true, hint: '12.5',
          error: figures ? null : 'Write numbers only, like 12.5.'),
      PickField('Date of the order', _day == null ? null : plainDate(isoDay(_day!)),
          hint: 'Choose the day', icon: Icons.event_outlined, onTap: () async {
        final d = await pickDay(context, now: _day, back: true);
        if (d != null) setState(() => _day = d);
      }),
      box('totalKm', 'Length in km', number: true, hint: '24.7'),
      box('description', 'About the work', lines: 3),
    ]);
  }
}

/// Road, mining and so on, by the names the website uses.
class WorkKindField extends StatelessWidget {
  const WorkKindField(this.box, {super.key, required this.onChanged});
  final TextEditingController box;
  final VoidCallback onChanged;
  static const _kinds = [
    'ROAD', 'MINING', 'IRRIGATION', 'COAL', 'BUILDING', 'POWER', 'INFRASTRUCTURE', 'OTHER'];
  @override
  Widget build(BuildContext context) =>
      PickField('Kind of work', box.text.trim().isEmpty ? null : box.text.trim(), onTap: () async {
        final k = await pickOne(context, 'Kind of work',
            [for (final k in _kinds) Choice(k, k, '', Icons.construction_rounded)]);
        if (k == null) return;
        box.text = k.value;
        onChanged();
      });
}
