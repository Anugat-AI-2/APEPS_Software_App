import 'dart:convert';

import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../sheet.dart';
import '../store.dart';
import '../tender_words.dart';
import '../theme.dart';
import '../widgets.dart';
import 'team_pages.dart' show noPeopleYet;

/// Excel lists: many tenders, customers, sales, machines or targets at once.
class ListsPage extends StatelessWidget {
  const ListsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final may = SampleScope.of(context).may;
    return CompactPage(
      title: 'Excel lists',
      subtitle: 'Add many at once from your phone',
      onHelp: onHelp,
      children: [
        RowGroup(indent: 66, children: [
          if (may('sales.manage_tenders'))
            LinkRow(Icons.public_rounded, 'Tenders', 'Builders who won new work',
                onTap: () => _upload(context, false)),
          if (may('customers.manage_master'))
            LinkRow(Icons.apartment_rounded, 'Customers', 'Companies you know already',
                onTap: () => _upload(context, true)),
          if (may('sales.manage_prices')) ...[
            LinkRow(Icons.receipt_long_rounded, 'Machines sold before', 'The maker\'s sales register',
                onTap: () => open(context, const RowListPage(RowKind.sales))),
            LinkRow(Icons.precision_manufacturing_outlined, 'Machines you sell',
                'Names and versions, prices come later',
                onTap: () => open(context, const RowListPage(RowKind.machines))),
          ],
          if (may('sales.set_targets'))
            LinkRow(Icons.flag_rounded, 'Targets', 'For the whole team, any month',
                onTap: () => open(context, const RowListPage(RowKind.targets))),
          if (may('sales.manage_directory'))
            LinkRow(Icons.groups_rounded, 'Sales team', 'New people, many at once',
                onTap: () => open(context, const RowListPage(RowKind.team))),
          if (may('sales.set_targets'))
            LinkRow(Icons.payments_outlined, 'Incentive steps', 'What each machine sold pays',
                onTap: () => open(context, const RowListPage(RowKind.steps))),
        ]),
        if (may('sales.manage_tenders') || may('customers.manage_master')) ...[
          const GroupTitle('Tender and customer lists'),
          const _Uploads(),
        ],
      ],
    );
  }

  Future<void> _upload(BuildContext context, bool customers) async {
    final how = await pickOne(
        context, customers ? 'Upload a customer list' : 'Upload a tender list', const [
      Choice(true, 'Choose the file', 'You check every line before it is saved',
          Icons.upload_file_rounded),
      Choice(false, 'Get the blank sheet', 'It has the right names on the first line',
          Icons.download_rounded),
    ]);
    if (how == null || !context.mounted) return;
    if (!how.value) {
      return keepSheet(context, customers ? 'customers.csv' : 'tenders.csv', blankSheet(customers
          ? 'SL No, Name, Project, Description, Division, Order Value (in Cr), Address, '
              'Contact Person, Email ID, Contact No, Date of Order, Total KM, Location'
          : 'SL No, Project, Description, Division, Order Value (in Cr), Awardee, '
              'Address of Awardee, Contact Person, Email ID, Contact No, Date of Order, '
              'Total KM, Location'));
    }
    final file = await SampleScope.of(context).chooseList();
    if (file == null || !context.mounted) return;
    dynamic said;
    final ok = await send(context, (s) async {
      said = await s.post('/sales/${customers ? 'customer' : 'tender'}-imports',
          {'originalFilename': file.name, 'fileContent': base64Encode(file.bytes)}) as Json;
    });
    if (ok && said != null && context.mounted) {
      open(context, CheckListPage('${said!['importId']}', customers: customers));
    }
  }
}

class _Uploads extends StatefulWidget {
  const _Uploads();
  @override
  State<_Uploads> createState() => _UploadsState();
}

class _UploadsState extends State<_Uploads> {
  final _picked = <String, String>{};
  static final _by = [
    Sieve<Json>('Kind', (l) => [l['target'] == 'customer' ? 'Customer lists' : 'Tender lists']),
    Sieve<Json>('Status', (l) => [l['status'] == 'committed' ? 'Finished' : 'To check']),
  ];

  @override
  Widget build(BuildContext context) => Loaded(
      load: (s) async => rowsOf(await s.get('/sales/tender-imports')),
      builder: (context, all) => all.isEmpty
          ? const Nothing('No lists yet', 'A list you upload stays here until it is finished',
              icon: Icons.upload_file_rounded)
          : Parts([
              Sieves(all, _by, picked: _picked, onChanged: () => setState(() {})),
              const SizedBox(height: 10),
              RowGroup(indent: 66, children: [
                for (final l in all)
                  if (Sieves.lets(l, _by, _picked))
                    LinkRow(
                        Icons.description_outlined,
                        '${l['original_filename']}',
                        [
                          l['target'] == 'customer' ? 'Customers' : 'Tenders',
                          l['status'] == 'committed'
                              ? 'finished'
                              : '${numOf(l['remaining_rows'] ?? l['total_rows'])} lines to check',
                          momentText(l['created_at']),
                        ].join(', '),
                        tone: l['status'] == 'committed' ? Tone.green : Tone.amber,
                        onTap: () => open(context,
                            CheckListPage('${l['id']}', customers: l['target'] == 'customer'))),
              ]),
            ]));
}

/// The lines of an uploaded tender or customer list. Wrong ones are corrected
/// here, then the ticked ones are saved together.
class CheckListPage extends StatefulWidget {
  const CheckListPage(this.id, {super.key, required this.customers});
  final String id;
  final bool customers;
  @override
  State<CheckListPage> createState() => _CheckListPageState();
}

class _CheckListPageState extends State<CheckListPage> {
  int _part = 0, _most = 60;
  String _find = '';
  final _picked = <String, String>{};

  /// Good lines are ticked from the start. These were taken out by hand.
  final _out = <String>{};
  static const _bad = {'flagged'}, _good = {'pending', 'valid', 'fixed'};

  Future<void> _save(List<Json> chosen, int others) async {
    final away = widget.customers ? 0 : chosen.where((r) => outsideArea(_now(r))).length;
    if (away > 0 &&
        !await sure(context, '$away outside Jharkhand',
            'We may sell in Jharkhand only. You can untick these lines, or save them anyway.',
            'Save them anyway')) {
      return;
    }
    if (!mounted) return;
    var throwAway = false;
    if (others > 0) {
      final what = await pickOne(context, 'And the other $others ${others == 1 ? 'line' : 'lines'}?', const [
        Choice(false, 'Keep them for later', 'They stay in this list', Icons.inventory_2_outlined),
        Choice(true, 'Throw them away', 'Only the ticked lines are kept', Icons.delete_outline_rounded),
      ]);
      if (what == null || !mounted) return;
      throwAway = what.value;
    }
    Json? said;
    final ok = await send(context, (s) async {
      said = await s.post(
          widget.customers
              ? '/sales/customer-imports/${widget.id}/commit'
              : '/sales/tender-imports/${widget.id}/commit',
          {'selectedRowIds': [for (final r in chosen) '${r['id']}'], 'discardRemaining': throwAway}) as Json?;
    });
    if (!ok || !mounted) return;
    final twice = numOf(said?['duplicatesSkipped']);
    showNote(context, '${said?['committed'] ?? chosen.length} saved'
        '${twice > 0 ? ', $twice were here already' : ''}');
  }

  Future<void> _emails(List<(Json, Json)> fixes) => send(context,
      done: '${fixes.length} ${fixes.length == 1 ? 'line is' : 'lines are'} right now', (s) async {
        for (final (row, right) in fixes) {
          await s.patch('/sales/tender-imports/rows/${row['id']}', {'corrected': right});
        }
      });

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Check the list',
      load: (s) async {
        final rows = rowsOf(await s.get('/sales/tender-imports/${widget.id}/rows'));
        try {
          return (rows, knownIn(rowsOf(await s.get('/sales/customer-directory'))));
        } on ApiProblem {
          // Not everybody may see the customers. The lines are still worth checking.
          return (rows, null);
        }
      },
      builder: (context, data) {
        final (all, known) = data;
        final by = [
          if (known != null)
            Sieve<Json>('Customer', (r) => [known(_now(r)) ? 'Already our customer' : 'New to us']),
          Sieve<Json>('Kind of work', (r) => [tenderWork(_now(r))]),
          Sieve<Json>('State', (r) => [tenderState(_now(r))], order: tenderStates),
          Sieve<Json>('Given by', (r) => [tenderOffice(_now(r))]),
          Sieve<Json>('Value', (r) => [tenderValue(_now(r))], order: tenderValues),
        ];
        final bad = all.where((r) => _bad.contains(r['status'])).toList();
        final good = all.where((r) => _good.contains(r['status'])).toList();
        final done = all.where((r) => r['status'] == 'committed').toList();
        final part = [bad, good, done][_part];
        final shown = [
          for (final r in part)
            if (_now(r).values.join(' ').toLowerCase().contains(_find) && Sieves.lets(r, by, _picked)) r,
        ];
        final chosen = good.where((r) => !_out.contains('${r['id']}')).toList();
        final fixes = [
          for (final r in bad)
            if (emailPutRight(r, _now(r)) case final right?) (r, right),
        ];
        final allIn = shown.every((r) => !_out.contains('${r['id']}'));
        return JobPage(
          title: 'Check the list',
          actions: [
            if (good.isNotEmpty)
              PrimaryButton(
                  chosen.isEmpty ? 'Tick a line first'
                      : 'Save ${chosen.length} ${chosen.length == 1 ? 'line' : 'lines'}',
                  icon: Icons.check_rounded,
                  onPressed: chosen.isEmpty
                      ? null : () => _save(chosen, bad.length + good.length - chosen.length)),
            if (bad.isNotEmpty || good.isNotEmpty)
              QuietButton('Throw this list away', () async {
                if (await sure(context, 'Throw this list away?',
                        'Lines you saved already stay. The others are gone.', 'Throw it away') &&
                    context.mounted) {
                  await send(context, close: true, done: 'The list is gone',
                      (s) => s.delete('/sales/tender-imports/${widget.id}'));
                }
              }),
          ],
          children: [
            Segments([('To fix', bad.length), ('Ready', good.length), ('Saved', done.length)],
                index: _part, onTap: (i) => setState(() {
                      _part = i;
                      _most = 60;
                    })),
            const SizedBox(height: 10),
            SearchField(hint: 'Find a company, place or person',
                onChanged: (q) => setState(() => _find = q)),
            const SizedBox(height: 8),
            Sieves(all, by, picked: _picked, onChanged: () => setState(() {})),
            const SizedBox(height: 8),
            if (_part == 0 && fixes.isNotEmpty)
              Notice(Icons.alternate_email_rounded,
                  '${fixes.length} ${fixes.length == 1 ? 'line has' : 'lines have'} only a wrong email. '
                  'We can move the phone or name to its own box.', tone: Tone.blue),
            if (_part == 0 && fixes.isNotEmpty) ...[
              QuietButton('Put the emails right', () => _emails(fixes)),
              const SizedBox(height: 10),
            ],
            if (_part == 1 && shown.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                    icon: Icon(allIn ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded),
                    label: Text(allIn ? 'Untick these ${shown.length}' : 'Tick these ${shown.length}'),
                    onPressed: () => setState(() {
                          final ids = shown.map((r) => '${r['id']}');
                          allIn ? _out.addAll(ids) : _out.removeAll(ids);
                        })),
              ),
            if (shown.isEmpty)
              part.isNotEmpty
                  ? const Nothing('No line fits', 'Search for something else, or clear the filters')
                  : Nothing(_part == 0 ? 'Nothing to fix' : 'No lines here',
                      _part == 0 ? 'See Ready, then save them' : 'Look in the other lists',
                      icon: Icons.check_rounded)
            else
              RowGroup(indent: 66, children: [
                for (final r in shown.take(_most)) _line(context, r, known),
              ]),
            if (shown.length > _most) ...[
              const SizedBox(height: 10),
              QuietButton('Show more', () => setState(() => _most += 60)),
            ],
          ],
        );
      });

  Widget _line(BuildContext context, Json r, bool Function(Json)? known) {
    final id = '${r['id']}', now = _now(r), in_ = !_out.contains(id);
    final name = _name(r).isEmpty ? 'Line ${r['row_number']}: no name' : _name(r);
    return LinkRow(
        _part == 0 ? Icons.error_outline_rounded : Icons.check_rounded,
        name,
        _part == 0
            ? 'Line ${r['row_number']}: ${_wrong(r)}'
            : [
                textOf(now['project']), textOf(now['location']),
                if (numOf(now['order_value_cr']) > 0) '₹${numOf(now['order_value_cr'])} Cr',
                if (known != null && known(now)) 'already our customer',
                if (!widget.customers && outsideArea(now)) 'outside Jharkhand',
              ].where((t) => t.isNotEmpty).join(', '),
        tone: _part == 0 ? Tone.red : Tone.green,
        leading: _part != 1
            ? null
            : SizedBox(
                width: 40,
                child: Checkbox(
                    value: in_,
                    semanticLabel: 'Save $name',
                    onChanged: (_) => setState(() => in_ ? _out.add(id) : _out.remove(id)))),
        onTap: _part == 2
            ? null
            : () => open(context, _FixLinePage(r, customers: widget.customers)));
  }

  String _name(Json r) => textOf(_now(r)['awardee']);
}

/// A line as it will be saved: what the file said, with the corrections.
Json _now(Json r) => {
      ...?r['normalized'] as Json?,
      ...?r['corrected'] as Json?,
    };

const _lineBoxes = {
  'awardee': 'Name of the company', 'project': 'What is the work?', 'division': 'Which office gave it?',
  'location': 'Where?', 'order_value_cr': 'Value in crore', 'order_date': 'Date of the order',
  'contact_person': 'Who to speak to', 'contact_no': 'Phone number', 'email': 'Email',
  'awardee_address': 'Address', 'total_km': 'Total km',
};

String _wrong(Json r) => [
      for (final i in rowsOf(r['issues']))
        '${_lineBoxes[i['field']]?.replaceAll('?', '').toLowerCase() ?? 'something'} ${switch (i['code']) {
          'missing' => 'is missing',
          'not_a_number' => 'is not a number',
          'not_a_date' => 'is not a date',
          'looks_like_phone' => 'looks like a phone number',
          'looks_like_email' => 'looks like an email',
          'multiple_values' => 'has more than one answer',
          _ => 'needs a look',
        }}',
    ].join(', ');

class _FixLinePage extends StatefulWidget {
  const _FixLinePage(this.line, {required this.customers});
  final Json line;
  final bool customers;
  @override
  State<_FixLinePage> createState() => _FixLinePageState();
}

class _FixLinePageState extends State<_FixLinePage> {
  late final _was = _now(widget.line);
  late final _boxes = {
    for (final k in _lineBoxes.keys) k: TextEditingController(text: textOf(_was[k])),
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
    final at = '/sales/tender-imports/rows/${widget.line['id']}';
    final wrong = {for (final i in rowsOf(widget.line['issues'])) i['field']};
    final km = numOf(_boxes['order_value_cr']!.text);
    return JobPage(
      title: 'Line ${widget.line['row_number']}',
      actions: [
        PrimaryButton('Save this line', icon: Icons.check_rounded,
            onPressed: _boxes['awardee']!.text.trim().isEmpty
                ? null
                : () => send(context, close: true, done: 'Line saved', (s) => s.patch(at, {
                      'corrected': {
                        for (final e in _boxes.entries)
                          if (e.value.text.trim() != textOf(_was[e.key]) || wrong.contains(e.key))
                            e.key: e.value.text.trim(),
                      },
                    }))),
        QuietButton('Leave this line out', () => send(context, close: true, done: 'Line left out',
            (s) => s.patch(at, {'discard': true}))),
      ],
      children: [
        if (wrong.isNotEmpty)
          Notice(Icons.error_outline_rounded, 'Please check: ${_wrong(widget.line)}.', tone: Tone.amber),
        for (final e in _lineBoxes.entries)
          LabelField(e.value, _boxes[e.key]!,
              email: e.key == 'email',
              error: wrong.contains(e.key) ? 'Check this one.' : null,
              help: switch (e.key) {
                'order_date' => 'Year, month, day: 2026-12-31',
                'order_value_cr' when km > 0 => shortRupees(km * 1e7),
                _ => null,
              },
              onChanged: () => setState(() {})),
      ],
    );
  }
}

/// Lists the phone reads itself, then the server checks before saving.
enum RowKind {
  sales('Machines sold before', '/sales/customer-sales/register',
      'Customer name, Model, District, Invoice No, Invoice date, Amount, Chassis No, Engine No',
      'Customer name and Model are needed. The same invoice is never added twice.'),
  machines('Machines you sell', '/sales/products/bulk', 'Model, Category, Version',
      'Model and Category are needed. Machines you have already are left alone.'),
  targets('Targets', '/sales/monthly-targets/bulk', 'Employee, Year, Month, Machines, Visits',
      'Employee can be the employee ID, the email or the full name. Month is 1 to 12.'),
  team('Sales team', '/sales/team-users/bulk',
      'Name, Email, Role, Employee ID, Phone, Location, ManagerName',
      'Name and Email are needed. Role is Sales Manager or Sales Executive. People you have '
          'already are left alone.'),
  steps('Incentive steps', '/sales/incentive-tiers',
      'Label, Min Units, Max Units, Incentive Per Unit (INR)',
      'Leave Max Units empty on the last line. The steps you have now are replaced.');

  const RowKind(this.title, this.path, this.columns, this.about);
  final String title, path, columns, about;

  Json send(Map<String, String> r) {
    num? number(List<String> names) =>
        num.tryParse(cellOf(r, names).replaceAll(RegExp('[₹, ]'), ''));
    Json full(Json row) => {
          for (final e in row.entries)
            if (e.value != null && e.value != '') e.key: e.value,
        };
    return switch (this) {
      sales => {
          'customerName': cellOf(r, const ['customer name', 'customer', 'name']),
          'modelName': cellOf(r, const ['model', 'model name', 'machine', 'product']),
          ...full({
            'district': cellOf(r, const ['district', 'place', 'location']),
            'invoiceNo': cellOf(r, const ['invoice no', 'invoice no.', 'invoice number', 'invoice']),
            'invoiceDate': dayInCell(cellOf(r, const ['invoice date', 'date', 'date of invoice'])),
            'amount': number(const ['amount', 'value', 'invoice amount', 'price']),
            'chassisNo': cellOf(r, const ['chassis no', 'chassis no.', 'chassis number', 'chassis', 'serial no']),
            'engineNo': cellOf(r, const ['engine no', 'engine no.', 'engine number', 'engine']),
          }),
        },
      machines => {
          'name': cellOf(r, const ['model', 'model name', 'name', 'machine', 'product']),
          ...full({
            'category': cellOf(r, const ['category', 'kind', 'type']),
            'version': cellOf(r, const ['version', 'variant', 'size']),
          }),
        },
      targets => {
          'employee': cellOf(r, const ['employee', 'employee id', 'name', 'email']),
          ...full({
            'year': number(const ['year']) ?? SampleModel.today.year,
            'month': number(const ['month']) ?? SampleModel.today.month,
            'unitsTarget': number(const ['machines', 'machine target', 'units', 'units target']),
            'visitsTarget': number(const ['visits', 'visit target', 'visits target']),
          }),
        },
      team => {
          'name': cellOf(r, const ['name', 'full name', 'employee']),
          'email': cellOf(r, const ['email', 'email id', 'work email']),
          'role': switch (cellOf(r, const ['role', 'job'])) {
            '' => 'sales_executive',
            final t => t.toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_'),
          },
          ...full({
            'employeeId': cellOf(r, const ['employee id', 'employeeid', 'id']),
            'phone': cellOf(r, const ['phone', 'mobile', 'mobile number']),
            'location': cellOf(r, const ['location', 'town', 'place']),
            'manager': cellOf(r, const ['managername', 'manager name', 'manager']),
          }),
        },
      steps => {
          'label': cellOf(r, const ['label', 'name', 'step']),
          'minUnits': number(const ['min units', 'minunits', 'from']),
          'maxUnits': number(const ['max units', 'maxunits', 'to']),
          'incentivePerUnit': number(
              const ['incentive per unit (inr)', 'incentiveperunit', 'incentive per unit', 'incentive']),
        },
    };
  }

  (String, String) show(Json r) => switch (this) {
        sales => ('${r['customerName']}', [
            '${r['modelName']}', textOf(r['invoiceDate']),
            if (r['amount'] != null) shortRupees(numOf(r['amount'])),
          ].where((t) => t.isNotEmpty).join(', ')),
        machines => ('${r['name']}', [textOf(r['category']), textOf(r['version'])]
            .where((t) => t.isNotEmpty).join(', ')),
        targets => ('${r['employee']}', '${r['month']}/${r['year']}: ${r['unitsTarget'] ?? 'same'} machines, '
            '${r['visitsTarget'] ?? 'same'} visits'),
        team => ('${r['name']}', [roleName('${r['role']}'), '${r['email']}'].join(', ')),
        steps => ('${r['label']}', '${r['minUnits']} '
            '${r['maxUnits'] == null ? 'or more' : 'to ${r['maxUnits']}'} machines, '
            '${rupees(numOf(r['incentivePerUnit']))} each'),
      };

  /// What the phone can see is wrong, for the lists the server has no trial
  /// for. [people] are on the sales team now.
  List<Json> problems(List<Json> rows, List<Json> people) {
    final found = <Json>[], seen = <String>{};
    for (final (i, r) in rows.indexed) {
      void no(String why) => found.add({'row': i + 1, 'message': why});
      switch (this) {
        case machines:
          if (textOf(r['name']).isEmpty) {
            no('no model');
          } else if (textOf(r['category']).isEmpty) {
            no('no category');
          }
        case team:
          final email = '${r['email']}'.toLowerCase(), boss = r.remove('manager') as String?;
          if (textOf(r['name']).isEmpty) no('no name');
          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
            no(email.isEmpty ? 'no email' : '$email is not an email address');
          } else if (!seen.add(email)) {
            no('$email is in the file twice');
          }
          if (boss != null) {
            final id = people.where((p) =>
                '${p['name']}'.toLowerCase() == boss.toLowerCase() ||
                '${p['email']}'.toLowerCase() == boss.toLowerCase()).firstOrNull?['id'];
            id == null ? no('nobody on the team is called $boss') : r['managerId'] = id;
          }
          r['employeeId'] ??= 'emp-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}$i';
        case steps:
          if (textOf(r['label']).isEmpty) no('no label');
          if (numOf(r['minUnits']) < 1) no('Min Units is a number from 1');
          if (r['incentivePerUnit'] == null) no('no incentive');
          if (r['maxUnits'] != null && numOf(r['maxUnits']) < numOf(r['minUnits'])) {
            no('Max Units is smaller than Min Units');
          }
          if (i > 0 && rows[i - 1]['maxUnits'] == null) {
            no('only the last line may have no Max Units');
          } else if (i > 0 && numOf(r['minUnits']) <= numOf(rows[i - 1]['maxUnits'])) {
            no('it starts inside the step before it');
          }
        case sales || targets:
      }
    }
    return found;
  }

  /// The server checks these lists itself before anything is saved.
  bool get hasTrial => this == sales || this == targets;
}

class RowListPage extends StatefulWidget {
  const RowListPage(this.kind, {super.key});
  final RowKind kind;
  @override
  State<RowListPage> createState() => _RowListPageState();
}

class _RowListPageState extends State<RowListPage> {
  List<Json>? _rows;
  String _file = '';
  Json _said = const {};
  RowKind get _kind => widget.kind;

  Future<void> _choose() async {
    final model = SampleScope.of(context), file = await model.chooseList();
    if (file == null || !mounted) return;
    final List<Json> rows;
    try {
      rows = [for (final r in readList(file.name, file.bytes)) _kind.send(r)];
      // Some lists have no trial on the server, so they are checked here.
      _said = !_kind.hasTrial
          ? {
              'problems': _kind.problems(rows, _kind == RowKind.team
                  ? rowsOf(await model.store.get('/sales/team-users')) : const []),
            }
          : await model.store.post(_kind.path, {'rows': rows, 'dryRun': true}) as Json? ?? const {};
    } on ApiProblem catch (e) {
      if (mounted) showNote(context, e.text);
      return;
    }
    if (mounted) {
      setState(() {
        _rows = rows;
        _file = file.name;
      });
    }
  }

  Future<void> _save() async {
    Json? said;
    final ok = await send(context, close: true, (s) async {
      try {
        said = await s.post(_kind.path, switch (_kind) {
          RowKind.machines => {'products': _rows},
          RowKind.team => {'users': _rows},
          RowKind.steps => {'tiers': _rows},
          _ => {'rows': _rows, 'dryRun': false},
        });
      } on ApiProblem catch (e) {
        throw _kind == RowKind.team ? noPeopleYet(e) : e;
      }
    });
    if (!ok || !mounted) return;
    final n = _rows!.length;
    showNote(context, switch (_kind) {
      RowKind.sales => '${said?['newSales'] ?? n} machines added',
      RowKind.machines => '${said?['created'] ?? n} machines added'
          '${numOf(said?['skipped']) > 0 ? ', ${said!['skipped']} were here already' : ''}',
      RowKind.targets => '${said?['applied'] ?? n} targets saved',
      RowKind.team => '${peopleText(numOf(said?['created'] ?? n))} added'
          '${numOf(said?['duplicatesSkipped']) > 0 ? ', ${said!['duplicatesSkipped']} were here already' : ''}',
      RowKind.steps => 'Incentive saved',
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows, wrong = rowsOf(_said['problems']);
    return JobPage(
      title: _kind.title,
      actions: rows == null
          ? [
              PrimaryButton('Choose the file', icon: Icons.upload_file_rounded, onPressed: _choose),
              QuietButton('Get the blank sheet', () => keepSheet(context,
                  '${_kind.title.toLowerCase().replaceAll(' ', '-')}.csv', blankSheet(_kind.columns))),
            ]
          : [
              PrimaryButton(wrong.isEmpty ? 'Save all ${rows.length}' : 'Fix the file first',
                  icon: Icons.check_rounded, onPressed: wrong.isEmpty ? _save : null),
              QuietButton('Choose another file', _choose),
            ],
      children: [
        if (rows == null) ...[
          Notice(Icons.table_chart_outlined, 'The first line of the file: ${_kind.columns}.',
              tone: Tone.blue),
          Notice(Icons.info_outline_rounded, '${_kind.about} Excel (.xlsx) and CSV both work.',
              tone: Tone.grey),
        ] else ...[
          Text(_file, style: AppText.body),
          const SizedBox(height: 8),
          if (wrong.isEmpty)
            Notice(Icons.check_circle_rounded, switch (_kind) {
              RowKind.sales => '${_said['newSales'] ?? rows.length} new machines for '
                  '${numOf(_said['newCustomers'])} new and ${numOf(_said['existingCustomers'])} known '
                  'customers. ${numOf(_said['alreadyLoaded'])} are here already.',
              _ => 'All ${rows.length} lines are good. Nothing is saved yet.',
            }, tone: Tone.green)
          else ...[
            const Notice(Icons.error_outline_rounded,
                'Correct these in the file and choose it again. Nothing was saved.', tone: Tone.red),
            RowGroup(indent: 66, children: [
              for (final p in wrong.take(100))
                CompactRow(
                    leading: const IconTile(Icons.error_outline_rounded, tone: Tone.red, size: 40),
                    title: 'Line ${numOf(p['row']) + 1} of the file',
                    text: '${p['message']}'),
            ]),
          ],
          GroupTitle('In the file', count: rows.length),
          RowGroup(indent: 66, children: [
            for (final r in rows.take(100))
              if (_kind.show(r) case (final name, final text))
                CompactRow(
                    leading: Monogram(name.isEmpty ? '?' : name, size: 40),
                    title: name.isEmpty ? 'No name' : name, text: text),
          ]),
          if (rows.length > 100)
            Padding(
                padding: const EdgeInsets.all(8),
                child: Text('and ${rows.length - 100} more', style: AppText.meta)),
        ],
      ],
    );
  }
}
