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
import '../theme.dart';
import '../widgets.dart';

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
        ]),
        if (may('sales.manage_tenders') || may('customers.manage_master')) ...[
          const GroupTitle('Tender and customer lists'),
          Loaded(
              load: (s) async => rowsOf(await s.get('/sales/tender-imports')),
              builder: (context, all) => all.isEmpty
                  ? const Nothing('No lists yet', 'A list you upload stays here until it is finished',
                      icon: Icons.upload_file_rounded)
                  : RowGroup(indent: 66, children: [
                      for (final l in all)
                        LinkRow(
                            Icons.description_outlined,
                            '${l['original_filename']}',
                            [
                              l['status'] == 'committed'
                                  ? 'finished'
                                  : '${numOf(l['remaining_rows'] ?? l['total_rows'])} lines to check',
                              momentText(l['created_at']),
                            ].join(', '),
                            tone: l['status'] == 'committed' ? Tone.green : Tone.amber,
                            onTap: () => open(context,
                                CheckListPage('${l['id']}', customers: l['target'] == 'customer'))),
                    ])),
        ],
      ],
    );
  }

  Future<void> _upload(BuildContext context, bool customers) async {
    if (!await sure(
            context,
            customers ? 'Upload a customer list' : 'Upload a tender list',
            'The first line needs names such as ${customers ? 'Name' : 'Awardee'}, Project, Division, '
            'Order Value (in Cr), Contact Person, Contact No and Location. You check every line '
            'before it is saved.',
            'Choose the file') ||
        !context.mounted) {
      return;
    }
    final file = await SampleScope.of(context).chooseList();
    if (file == null || !context.mounted) return;
    Json? said;
    final ok = await send(context, (s) async {
      said = await s.post('/sales/${customers ? 'customer' : 'tender'}-imports',
          {'originalFilename': file.name, 'fileContent': base64Encode(file.bytes)}) as Json;
    });
    if (ok && said != null && context.mounted) {
      open(context, CheckListPage('${said!['importId']}', customers: customers));
    }
  }
}

/// The lines of an uploaded tender or customer list. Wrong ones are corrected
/// here, then all good ones are saved together.
class CheckListPage extends StatefulWidget {
  const CheckListPage(this.id, {super.key, required this.customers});
  final String id;
  final bool customers;
  @override
  State<CheckListPage> createState() => _CheckListPageState();
}

class _CheckListPageState extends State<CheckListPage> {
  int _part = 0;
  static const _bad = {'flagged'}, _good = {'pending', 'valid', 'fixed'};

  Future<void> _save(int ready) async {
    Json? said;
    final ok = await send(context, (s) async {
      said = await s.post(
          widget.customers
              ? '/sales/customer-imports/${widget.id}/commit'
              : '/sales/tender-imports/${widget.id}/commit',
          const {}) as Json?;
    });
    if (!ok || !mounted) return;
    final twice = numOf(said?['duplicatesSkipped']);
    showNote(context, '${said?['committed'] ?? ready} saved'
        '${twice > 0 ? ', $twice were here already' : ''}');
  }

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Check the list',
      load: (s) async => rowsOf(await s.get('/sales/tender-imports/${widget.id}/rows')),
      builder: (context, all) {
        final bad = all.where((r) => _bad.contains(r['status'])).toList();
        final good = all.where((r) => _good.contains(r['status'])).toList();
        final done = all.where((r) => r['status'] == 'committed').toList();
        final shown = [bad, good, done][_part];
        return JobPage(
          title: 'Check the list',
          actions: [
            if (good.isNotEmpty)
              PrimaryButton('Save ${good.length} ${good.length == 1 ? 'line' : 'lines'}',
                  icon: Icons.check_rounded, onPressed: () => _save(good.length)),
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
                index: _part, onTap: (i) => setState(() => _part = i)),
            const SizedBox(height: 10),
            if (shown.isEmpty)
              Nothing(_part == 0 ? 'Nothing to fix' : 'No lines here',
                  _part == 0 ? 'See Ready, then save them' : 'Look in the other lists',
                  icon: Icons.check_rounded)
            else
              RowGroup(indent: 66, children: [
                for (final r in shown)
                  LinkRow(
                      _part == 0 ? Icons.error_outline_rounded : Icons.check_rounded,
                      _name(r).isEmpty ? 'Line ${r['row_number']}: no name' : _name(r),
                      _part == 0
                          ? 'Line ${r['row_number']}: ${_wrong(r)}'
                          : [textOf(_now(r)['project']), textOf(_now(r)['location'])]
                              .where((t) => t.isNotEmpty).join(', '),
                      tone: _part == 0 ? Tone.red : Tone.green,
                      onTap: _part == 2
                          ? null
                          : () => open(context, _FixLinePage(r, customers: widget.customers))),
              ]),
          ],
        );
      });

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
      'Employee can be the employee ID, the email or the full name. Month is 1 to 12.');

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
      };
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
      // The server has no trial for machines, so names are checked here.
      _said = _kind == RowKind.machines
          ? {
              'problems': [
                for (final (i, r) in rows.indexed)
                  if (textOf(r['name']).isEmpty || textOf(r['category']).isEmpty)
                    {'row': i + 1, 'message': 'no ${textOf(r['name']).isEmpty ? 'model' : 'category'}'},
              ],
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
      said = await s.post(_kind.path, _kind == RowKind.machines
          ? {'products': _rows}
          : {'rows': _rows, 'dryRun': false}) as Json?;
    });
    if (!ok || !mounted) return;
    final n = _rows!.length;
    showNote(context, switch (_kind) {
      RowKind.sales => '${said?['newSales'] ?? n} machines added',
      RowKind.machines => '${said?['created'] ?? n} machines added'
          '${numOf(said?['skipped']) > 0 ? ', ${said!['skipped']} were here already' : ''}',
      RowKind.targets => '${said?['applied'] ?? n} targets saved',
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows, wrong = rowsOf(_said['problems']);
    return JobPage(
      title: _kind.title,
      actions: rows == null
          ? [PrimaryButton('Choose the file', icon: Icons.upload_file_rounded, onPressed: _choose)]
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
