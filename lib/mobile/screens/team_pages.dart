import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_people.dart';

String _monthAsk(DateTime m) => 'year=${m.year}&month=${m.month}';

/// What one more machine pays, by how many were sold in the month.
class _Tiers extends StatelessWidget {
  const _Tiers(this.tiers, {this.sold});
  final List<Json> tiers;

  /// Marks the step this many machines reach.
  final int? sold;
  @override
  Widget build(BuildContext context) => tiers.isEmpty
      ? const Nothing('No incentive is set yet', 'Your GM decides it',
          icon: Icons.redeem_outlined)
      : RowGroup(indent: 66, children: [
          for (final t in tiers)
            CompactRow(
                leading: IconTile(Icons.redeem_outlined,
                    tone: _here(t) ? Tone.green : Tone.grey, size: 40),
                title: '${rupees(numOf(t['incentive_per_unit']))} for each machine',
                text: '${t['max_units'] == null ? '${t['min_units']} or more' : '${t['min_units']} to ${t['max_units']}'} in a month'
                    '${_here(t) ? ', you are here' : ''}'),
        ]);

  bool _here(Json t) => sold != null && sold! >= numOf(t['min_units']) &&
      (t['max_units'] == null || sold! <= numOf(t['max_units']));
}

class _Earned extends StatelessWidget {
  const _Earned(this.rows);
  final List<Json> rows;
  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? const Nothing('Nothing earned yet', 'It shows up when an order is won and paid')
      : RowGroup(indent: 66, children: [
          for (final r in rows)
            CompactRow(
                leading: const IconTile(Icons.currency_rupee_rounded, tone: Tone.green, size: 40),
                title: rupees(numOf(r['incentive_earned'])),
                text: '${r['employee_name']}, ${plainDate(r['date_earned'])}, '
                    '${r['status'] == 'paid' ? 'paid' : 'not paid yet'}'),
        ]);
}

/// A Sales Manager's own month.
class TargetsPage extends StatefulWidget {
  const TargetsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<TargetsPage> createState() => _TargetsPageState();
}

class _TargetsPageState extends State<TargetsPage> {
  DateTime _month = thisMonth;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Targets',
        subtitle: 'Machines and visits per month',
        onHelp: widget.onHelp,
        children: [
          MonthSwitch(_month, ahead: 12, onChanged: (m) => setState(() => _month = m)),
          Loaded(
              about: _month,
              load: (s) => Future.wait([
                    s.get('/sales/monthly-targets?${_monthAsk(_month)}'),
                    s.get('/sales/incentive-tiers'),
                    s.get('/sales/incentives'),
                  ]),
              builder: (context, all) {
                final t = rowsOf(all[0]).firstOrNull;
                return Parts([
                  if (t == null)
                    const Nothing('No target is set', 'Your GM sets one for each month',
                        icon: Icons.flag_outlined)
                  else
                    AppCard(
                      child: Parts([
                        GoalRow('Machines sold', numOf(t['achievedUnits']),
                            numOf(t['unitsTarget']), color: AppColors.green),
                        GoalRow('Visits that count', numOf(t['achievedVisits']),
                            numOf(t['visitsTarget'])),
                        const SizedBox(height: 4),
                        Text(_left(t), style: AppText.meta),
                      ]),
                    ),
                  const SizedBox(height: 10),
                  RowGroup(children: [_PlanRow(_month)]),
                  const GroupTitle('Incentive'),
                  _Tiers(rowsOf(all[1]), sold: t == null ? null : numOf(t['achievedUnits']).toInt()),
                  const GroupTitle('What you earned'),
                  _Earned(rowsOf(all[2])),
                ]);
              }),
        ],
      );

  static String _left(Json t) {
    final units = numOf(t['unitsTarget']) - numOf(t['achievedUnits']);
    final visits = numOf(t['visitsTarget']) - numOf(t['achievedVisits']);
    return units <= 0 && visits <= 0
        ? 'You reached both targets. Well done!'
        : 'Still to do: ${[
            if (units > 0) '$units ${units == 1 ? 'machine' : 'machines'}',
            if (visits > 0) '$visits ${visits == 1 ? 'visit' : 'visits'}',
          ].join(' and ')}.';
  }
}

/// The sales team, how each one is doing, and what they should reach.
class TeamPage extends StatefulWidget {
  const TeamPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  DateTime _month = thisMonth;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Team and targets',
        subtitle: 'Tap a person to set their target',
        onHelp: widget.onHelp,
        footer: !SampleScope.of(context).may('sales.manage_directory')
            ? null
            : PrimaryButton('Add a person', icon: Icons.person_add_alt_1_rounded,
                onPressed: () => open(context,
                    // Who looks after logins has the fuller form.
                    SampleScope.of(context).may('users.manage')
                        ? const EditPersonPage() : const _AddSeller())),
        children: [
          MonthSwitch(_month, ahead: 12, onChanged: (m) => setState(() => _month = m)),
          Loaded(
              about: _month,
              load: (s) => Future.wait([
                    s.get('/sales/monthly-targets?${_monthAsk(_month)}'),
                    s.get('/sales/team-users'),
                    s.get('/sales/incentive-tiers'),
                    s.get('/sales/incentives'),
                  ]),
              builder: (context, all) {
                final targets = rowsOf(all[0]), people = rowsOf(all[1]);
                final without = targets.where((t) => t['isSet'] == false).length;
                final others = people
                    .where((p) => !targets.any((t) => t['employeeId'] == p['id']))
                    .toList();
                num sum(String k) => targets.fold(0, (s, t) => s + numOf(t[k]));
                return Parts([
                  AppCard(
                    child: Parts([
                      GoalRow('Machines, whole team', sum('achievedUnits'), sum('unitsTarget'),
                          color: AppColors.green),
                      GoalRow('Visits, whole team', sum('achievedVisits'), sum('visitsTarget')),
                    ]),
                  ),
                  if (without > 0) ...[
                    const SizedBox(height: 10),
                    Notice(Icons.flag_outlined,
                        '${peopleText(without)} ${without == 1 ? 'has' : 'have'} no target for this month.',
                        tone: Tone.amber),
                  ],
                  const SizedBox(height: 10),
                  RowGroup(children: [_PlanRow(_month)]),
                  GroupTitle('Who has a target',
                      action: SampleScope.of(context).may('sales.set_targets') ? 'Same for all' : null,
                      onAction: () => open(context, _SameTarget(targets, _month))),
                  RowGroup(indent: 66, children: [
                    for (final t in targets)
                      LinkRow(Icons.person_rounded, '${t['employeeName']}',
                          t['isSet'] == false
                              ? 'No target yet. ${t['achievedUnits']} machines, ${t['achievedVisits']} visits'
                              : '${t['achievedUnits']} of ${t['unitsTarget']} machines, '
                          '${t['achievedVisits']} of ${t['visitsTarget']} visits',
                          leading: Monogram('${t['employeeName']}', size: 40),
                          onTap: () => open(context, _PersonTarget(t,
                              people.where((p) => p['id'] == t['employeeId']).firstOrNull,
                              _month))),
                  ]),
                  if (others.isNotEmpty) ...[
                    const GroupTitle('Others on the team'),
                    RowGroup(indent: 66, children: [
                      for (final p in others)
                        LinkRow(Icons.call_rounded, '${p['name']}',
                            '${roleName('${p['role']}')}, ${textOf(p['location'])}',
                            leading: Monogram('${p['name']}', size: 40),
                            onTap: () => callPerson(context, '${p['name']}', p['phone'] as String?)),
                    ]),
                  ],
                  GroupTitle('Incentive',
                      action: SampleScope.of(context).may('sales.set_targets') ? 'Change' : null,
                      onAction: () => open(context, _TierPage(rowsOf(all[2])))),
                  _Tiers(rowsOf(all[2])),
                  const GroupTitle('Earned by the team'),
                  _Earned(rowsOf(all[3])),
                ]);
              }),
        ],
      );
}

class _PlanRow extends StatelessWidget {
  const _PlanRow(this.month);
  final DateTime month;
  @override
  Widget build(BuildContext context) => LinkRow(Icons.calendar_view_month_rounded,
      'Plan for 7 months', 'Machines to sell, month by month', tone: Tone.amber,
      onTap: () => open(context, _SeasonPage(month)));
}

/// Machines to sell, by person and month.
class _SeasonPage extends StatefulWidget {
  const _SeasonPage(this.from);
  final DateTime from;
  @override
  State<_SeasonPage> createState() => _SeasonPageState();
}

class _SeasonPageState extends State<_SeasonPage> {
  static const _count = 7;
  late DateTime _from = widget.from;

  @override
  Widget build(BuildContext context) {
    final months = [for (var i = 0; i < _count; i++) DateTime(_from.year, _from.month + i)];
    final may = SampleScope.of(context).may('sales.set_targets');
    return JobPage(title: 'Plan for 7 months', actions: const [], children: [
      MonthSwitch(_from, ahead: 12, onChanged: (m) => setState(() => _from = m)),
      Text(may ? 'Tap a month to change it.' : 'Your GM sets these.',
          textAlign: TextAlign.center, style: AppText.meta),
      const SizedBox(height: 10),
      Loaded(
          about: _from,
          load: (s) async =>
              rowsOf(await s.get('/sales/monthly-targets?${_monthAsk(_from)}&months=$_count')),
          builder: (context, rows) {
            bool of(Json r, DateTime m) => r['year'] == m.year && r['month'] == m.month;
            num sum(Iterable<Json> r) => r.fold(0, (s, t) => s + numOf(t['unitsTarget']));
            final people = {for (final r in rows) '${r['employeeId']}': '${r['employeeName']}'};
            if (people.isEmpty) {
              return const Nothing('Nobody has a target here', 'Targets are for people who sell',
                  icon: Icons.flag_outlined);
            }
            return Parts([
              if (people.length > 1)
                _card('Whole team', sum(rows), [
                  for (final m in months) (m, '${sum(rows.where((r) => of(r, m)))}', '', null),
                ]),
              for (final p in people.entries)
                _card(p.value, sum(rows.where((r) => r['employeeId'] == p.key)), [
                  for (final m in months)
                    if (rows.where((r) => r['employeeId'] == p.key && of(r, m)).firstOrNull
                        case final t?)
                      (m, t['isSet'] == false ? '-' : '${t['unitsTarget']}',
                          m.isAfter(thisMonth) ? '' : '${t['achievedUnits']} sold',
                          may ? () => open(context, _PersonTarget(t, null, m)) : null),
                ]),
            ]);
          }),
    ]);
  }

  Widget _card(String name, num total, List<(DateTime, String, String, VoidCallback?)> months) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 0, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(children: [
                  Expanded(child: Text(name, style: AppText.row)),
                  const SizedBox(width: 8),
                  Text('$total in all', style: AppText.meta),
                ])),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (m, goal, sold, onTap) in months)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: onTap != null,
                      label: '$name, ${monthName(m)}: $goal $sold',
                      excludeSemantics: true,
                      onTap: onTap,
                      child: Material(
                        color: m == thisMonth ? AppColors.blueSoft : AppColors.canvas,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onTap,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 64),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            child: Column(children: [
                              Text(monthName(m).substring(0, 3), style: AppText.meta),
                              Text(goal, style: AppText.section),
                              if (sold.isNotEmpty) Text(sold, style: AppText.meta),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      );
}

/// One target for many people, sent in one go.
class _SameTarget extends StatefulWidget {
  const _SameTarget(this.people, this.month);
  final List<Json> people;
  final DateTime month;
  @override
  State<_SameTarget> createState() => _SameTargetState();
}

class _SameTargetState extends State<_SameTarget> {
  final _units = TextEditingController(), _visits = TextEditingController();
  late final _for = {for (final p in widget.people) '${p['employeeId']}'};

  @override
  void dispose() {
    _units.dispose();
    _visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final units = int.tryParse(_units.text), visits = int.tryParse(_visits.text);
    final ready = units != null && visits != null && _for.isNotEmpty;
    return JobPage(
      title: 'Same target for all',
      actions: [
        PrimaryButton('Save for ${peopleText(_for.length)}',
            onPressed: !ready
                ? null
                : () => send(context, close: true, done: 'Targets saved',
                    (s) => s.post('/sales/monthly-targets/bulk', {
                          'rows': [
                            for (final p in widget.people)
                              if (_for.contains('${p['employeeId']}'))
                                {'employee': p['employeeCode'] ?? p['employeeName'],
                                  'year': widget.month.year, 'month': widget.month.month,
                                  'unitsTarget': units, 'visitsTarget': visits},
                          ],
                          'dryRun': false,
                        }))),
      ],
      children: [
        Text(monthName(widget.month), style: AppText.pageTitle),
        const SizedBox(height: 14),
        LabelField('Machines to sell, each', _units, number: true, onChanged: () => setState(() {})),
        LabelField('Visits to make, each', _visits, number: true, onChanged: () => setState(() {})),
        const GroupTitle('For whom?'),
        RowGroup(children: [
          for (final p in widget.people)
            CheckboxListTile(
                value: _for.contains('${p['employeeId']}'),
                title: Text('${p['employeeName']}', style: AppText.row),
                subtitle: Text('${p['unitsTarget']} machines and ${p['visitsTarget']} visits now',
                    style: AppText.meta),
                onChanged: (on) => setState(() => on == true
                    ? _for.add('${p['employeeId']}') : _for.remove('${p['employeeId']}'))),
        ]),
      ],
    );
  }
}

/// The server refuses new people to a GM for now.
ApiProblem noPeopleYet(ApiProblem e) => e.status != 403
    ? e
    : const ApiProblem('The server does not let you add people yet. '
        'Ask the administrator or the CEO to add them.', 403);

/// The GM can add people to their own sales team.
class _AddSeller extends StatefulWidget {
  const _AddSeller();
  @override
  State<_AddSeller> createState() => _AddSellerState();
}

class _AddSellerState extends State<_AddSeller> {
  final _boxes = {
    for (final k in ['name', 'employeeId', 'email', 'phone', 'location']) k: TextEditingController(),
  };
  bool _desk = false;

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String at(String k) => _boxes[k]!.text.trim();
    final ready = at('name').isNotEmpty && at('employeeId').isNotEmpty && at('email').contains('@');
    void again() => setState(() {});
    return JobPage(
      title: 'Add a person',
      actions: [
        PrimaryButton(ready ? 'Add ${at('name')}' : 'Fill in the first three',
            onPressed: !ready
                ? null
                : () => send(context, close: true, done: '${at('name')} is on your team',
                        (s) async {
                      try {
                        await s.post('/sales/team-users', {
                          for (final k in _boxes.keys) if (at(k).isNotEmpty) k: at(k),
                          'role': _desk ? 'sales_executive' : 'sales_manager',
                        });
                      } on ApiProblem catch (e) {
                        throw noPeopleYet(e);
                      }
                    })),
      ],
      children: [
        LabelField('Full name', _boxes['name']!, onChanged: again),
        LabelField('Employee ID', _boxes['employeeId']!, capitals: true, onChanged: again),
        LabelField('Work email', _boxes['email']!, email: true, onChanged: again,
            help: 'They sign in with it.'),
        LabelField('Mobile number', _boxes['phone']!, number: true),
        LabelField('Town', _boxes['location']!),
        const Text('What will they do?', style: AppText.row),
        const SizedBox(height: 8),
        PillRow(const ['Visit customers', 'Work at the desk'],
            selected: _desk ? 'Work at the desk' : 'Visit customers',
            onTap: (t) => setState(() => _desk = t == 'Work at the desk')),
      ],
    );
  }
}

class _PersonTarget extends StatefulWidget {
  const _PersonTarget(this.target, this.person, this.month);
  final Json target;
  final Json? person;
  final DateTime month;
  @override
  State<_PersonTarget> createState() => _PersonTargetState();
}

class _PersonTargetState extends State<_PersonTarget> {
  late final _units = TextEditingController(text: '${widget.target['unitsTarget']}');
  late final _visits = TextEditingController(text: '${widget.target['visitsTarget']}');

  @override
  void dispose() {
    _units.dispose();
    _visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.target, name = '${t['employeeName']}';
    final phone = widget.person?['phone'] as String?;
    final units = int.tryParse(_units.text), visits = int.tryParse(_visits.text);
    return JobPage(
      title: name,
      actions: [
        if (SampleScope.of(context).may('sales.set_targets'))
          PrimaryButton('Save target', icon: Icons.check_rounded,
              onPressed: units == null || visits == null
                  ? null
                  : () => send(context, close: true, done: 'Target saved for $name',
                      (s) => s.post('/sales/monthly-targets', {
                            'employeeId': t['employeeId'], 'year': widget.month.year,
                            'month': widget.month.month, 'unitsTarget': units,
                            'visitsTarget': visits,
                          }))),
        if (widget.person != null && SampleScope.of(context).may('sales.manage_directory') &&
            t['employeeId'] != SampleScope.of(context).personId)
          QuietButton('Take off the team', () async {
            if (await sure(context, 'Take $name off the team?',
                    'They cannot sign in any more. Their leads and visits stay.', 'Take them off') &&
                context.mounted) {
              await send(context, close: true, done: '$name is off the team',
                  (s) => s.post('/sales/team-users/${Uri.encodeComponent('${t['employeeId']}')}/deactivate'));
            }
          }),
      ],
      children: [
        if (widget.person != null) Row(children: [
          RoundAction(Icons.call_rounded, 'Call', onTap: () => callPerson(context, name, phone)),
          RoundAction(Icons.chat_rounded, 'WhatsApp',
              onTap: () => messagePerson(context, name, phone)),
        ]),
        GroupTitle(monthName(widget.month)),
        AppCard(
          child: Parts([
            GoalRow('Machines', numOf(t['achievedUnits']), numOf(t['unitsTarget']),
                color: AppColors.green),
            GoalRow('Visits', numOf(t['achievedVisits']), numOf(t['visitsTarget'])),
          ]),
        ),
        const GroupTitle('Target for this month'),
        LabelField('Machines to sell', _units, number: true, onChanged: () => setState(() {})),
        LabelField('Visits to make', _visits, number: true, onChanged: () => setState(() {})),
      ],
    );
  }
}

class _TierPage extends StatefulWidget {
  const _TierPage(this.tiers);
  final List<Json> tiers;
  @override
  State<_TierPage> createState() => _TierPageState();
}

class _TierPageState extends State<_TierPage> {
  /// From how many machines, and what each one pays.
  late final List<(TextEditingController, TextEditingController)> _steps = [
    for (final t in widget.tiers.isEmpty
        ? const [{'min_units': 1, 'incentive_per_unit': ''}]
        : widget.tiers)
      (TextEditingController(text: '${t['min_units']}'),
          TextEditingController(text: t['incentive_per_unit'] == ''
              ? '' : groupDigits('${numOf(t['incentive_per_unit']).round()}'))),
  ];

  @override
  void dispose() {
    for (final (a, b) in _steps) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  void _save() {
    final rows = [
      for (final (from, pays) in _steps) (int.tryParse(from.text), moneyIn(pays)),
    ];
    if (rows.any((r) => r.$1 == null || r.$1! < 1 || r.$2 == null)) {
      return showNote(context, 'Fill in every box.');
    }
    rows.sort((a, b) => a.$1!.compareTo(b.$1!));
    for (var i = 1; i < rows.length; i++) {
      if (rows[i].$1 == rows[i - 1].$1) {
        return showNote(context, 'Two steps start at the same number.');
      }
    }
    send(context, close: true, done: 'Incentive saved',
        (s) => s.post('/sales/incentive-tiers', {
              'tiers': [
                for (final (i, r) in rows.indexed)
                  {
                    'label': i + 1 == rows.length ? '${r.$1} or more' : '${r.$1} to ${rows[i + 1].$1! - 1}',
                    'minUnits': r.$1,
                    'maxUnits': i + 1 == rows.length ? null : rows[i + 1].$1! - 1,
                    'incentivePerUnit': r.$2,
                  },
              ],
            }));
  }

  @override
  Widget build(BuildContext context) => JobPage(
        title: 'Incentive',
        actions: [PrimaryButton('Save', icon: Icons.check_rounded, onPressed: _save)],
        children: [
          const Notice(Icons.info_outline_rounded,
              'Each step says what one machine pays once somebody sold that many in a month.',
              tone: Tone.blue),
          for (final (i, (from, pays)) in _steps.indexed) ...[
            GroupTitle('Step ${i + 1}',
                action: _steps.length > 1 ? 'Remove' : null,
                onAction: () => setState(() => _steps.removeAt(i))),
            LabelField('From how many machines?', from, number: true),
            LabelField('For each machine', pays, money: true),
          ],
          OutlinedButton.icon(
              onPressed: () => setState(
                  () => _steps.add((TextEditingController(), TextEditingController()))),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a step')),
        ],
      );
}

// ---- Products and prices ----

class PricesPage extends StatefulWidget {
  const PricesPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<PricesPage> createState() => _PricesPageState();
}

class _PricesPageState extends State<PricesPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Products and prices',
        subtitle: 'What each machine costs',
        onHelp: widget.onHelp,
        footer: !SampleScope.of(context).may('sales.manage_prices')
            ? null
            : PrimaryButton('Add a machine', icon: Icons.add_rounded,
                onPressed: () => open(context, const _AddMachine())),
        children: [
          SearchField(hint: 'Find a machine', onChanged: (q) => setState(() => _query = q)),
          const SizedBox(height: 10),
          Loaded(
              load: (s) => Future.wait([
                s.get('/sales/products?includeInactive=true'), s.get('/sales/gst-rates'),
                if (SampleScope.of(context).may('sales.manage_prices')) s.get('/sales/product-settings')
                else Future.value(const []),
              ]),
              builder: (context, all) {
                // Newest first, so the rate of today is the first that has begun.
                final rates = rowsOf(all[1])
                    .where((r) => r['category'] == null && !_later(r['validFrom'])).toList();
                final kinds = {for (final p in rowsOf(all[0])) if (p['category'] != null) '${p['category']}'};
                final found = rowsOf(all[0])
                    .where((p) => '${p['name']} ${p['category']}'.toLowerCase().contains(_query))
                    .toList();
                return Parts([
                  RowGroup(children: [
                    LinkRow(Icons.percent_rounded,
                        rates.isEmpty ? 'GST is not set' : 'GST is ${numOf(rates.first['ratePercent'])}%',
                        rates.isEmpty ? 'Tap to set it' : 'Since ${plainDate(rates.first['validFrom'])}',
                        tone: Tone.amber, onTap: () => open(context, _GstPage(kinds))),
                    if (SampleScope.of(context).may('sales.manage_prices'))
                      LinkRow(Icons.rule_rounded, 'Price outside the limits',
                          rowsOf(all[2]).any((r) => r['outOfRangeRule'] == 'gm_approval')
                              ? 'The GM decides' : 'Not allowed',
                          onTap: () => _limits(context)),
                  ]),
                  for (final kind in {for (final p in found) '${p['category'] ?? 'Machines'}'}) ...[
                    GroupTitle(kind),
                    RowGroup(indent: 66, children: [
                      for (final p in found)
                        if ('${p['category'] ?? 'Machines'}' == kind)
                          LinkRow(
                              Icons.precision_manufacturing_outlined,
                              '${p['name']}',
                              [
                                if (p['isActive'] == false) 'Not sold now',
                                p['price'] == null ? 'No price yet'
                                    : '${shortRupees(numOf(p['price']['standardPrice']))} before tax',
                                if (textOf(p['version']).isNotEmpty) '${p['version']}',
                              ].join(', '),
                              onTap: () => open(context, _ProductPage(p))),
                    ]),
                  ],
                  if (found.isEmpty) const Nothing('No machine here', 'Try another word'),
                ]);
              }),
        ],
      );
}

Future<void> _limits(BuildContext context) async {
  final rule = await pickOne(context, 'A price below the lowest or above the highest?', const [
    Choice('block', 'Not allowed', 'The quotation cannot be saved', Icons.block_rounded),
    Choice('gm_approval', 'The GM decides', 'It waits in Approvals', Icons.verified_outlined),
  ]);
  if (rule == null || !context.mounted) return;
  await send(context, done: 'Saved: ${rule.title.toLowerCase()}',
      (s) => s.post('/sales/product-settings', {'outOfRangeRule': rule.value}));
}

class _AddMachine extends StatefulWidget {
  const _AddMachine();
  @override
  State<_AddMachine> createState() => _AddMachineState();
}

class _AddMachineState extends State<_AddMachine> {
  final _name = TextEditingController(), _kind = TextEditingController(),
      _version = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _kind, _version]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim(), kind = _kind.text.trim(), version = _version.text.trim();
    void again() => setState(() {});
    return JobPage(title: 'Add a machine', actions: [
      PrimaryButton('Add it',
          onPressed: name.isEmpty || kind.isEmpty
              ? null
              : () => send(context, close: true, done: '$name added. Now set its price.',
                  (s) => s.post('/sales/products', {
                        'name': name, 'category': kind, if (version.isNotEmpty) 'version': version,
                      }))),
    ], children: [
      LabelField('Name', _name, hint: 'Ajax Self Loading Mixer', onChanged: again),
      LabelField('Kind', _kind, hint: 'Self Loading Mixer', onChanged: again),
      Loaded(
          load: (s) async => {
                for (final p in rowsOf(await s.get('/sales/products?includeInactive=true')))
                  if (p['category'] != null) '${p['category']}',
              }.toList(),
          builder: (context, kinds) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: PillRow(kinds, selected: kind, onTap: (k) => setState(() => _kind.text = k)))),
      LabelField('Version', _version, hint: 'SL 2.5, optional'),
      const Notice(Icons.upload_file_rounded, 'Many at once? Use Excel lists in More.', tone: Tone.blue),
    ]);
  }
}

/// Adds, changes or takes away the picture of a machine.
Future<void> _picture(BuildContext context, Json product, bool has) async {
  final how = await pickOne(context, 'Picture of this machine', [
    const Choice('camera', 'Take a photo', '', Icons.photo_camera_outlined),
    const Choice('gallery', 'Choose from the phone', '', Icons.photo_library_outlined),
    if (has) const Choice('', 'Take the picture away', '', Icons.delete_outline_rounded),
  ]);
  if (how == null || !context.mounted) return;
  final at = '/sales/products/${Uri.encodeComponent('${product['id']}')}/image';
  if (how.value.isEmpty) {
    await send(context, done: 'Picture taken away', (s) => s.post(at, const {'objectKey': Cleared()}));
    return;
  }
  final PaperFile? file;
  try {
    file = await SampleScope.of(context).choosePaper(how.value, '${product['name']}');
  } catch (_) {
    if (context.mounted) showNote(context, 'The picture could not be opened.');
    return;
  }
  if (file == null || !context.mounted) return;
  final f = file;
  if (f.type != 'image/jpeg') return showNote(context, 'Please choose a photo.');
  await send(context, done: 'Picture saved', (s) async => s.post(at, {
        'objectKey': await s.sendFile('/media/presign-upload',
            {'category': 'product-image', 'contentType': f.type}, f.type, f.bytes),
      }));
}

class _ProductPage extends StatelessWidget {
  const _ProductPage(this.product);
  final Json product;
  @override
  Widget build(BuildContext context) {
    final p = product, may = SampleScope.of(context).may('sales.manage_prices');
    return Loaded(
        page: 'Machine',
        load: (s) => Future.wait([
              s.get('/sales/products/${p['id']}/price-history'),
              s.get('/sales/products?includeInactive=true'),
            ]),
        builder: (context, all) => _page(context, rowsOf(all[0]), may,
            rowsOf(all[1]).where((o) => o['id'] == p['id']).firstOrNull ?? p,
            rowsOf(all[1]).every((o) => o['id'] != p['id'] || o['isActive'] != false)));
  }

  Widget _page(BuildContext context, List<Json> old, bool may, Json product, bool sold) {
    // A price that starts later is in the list already, but does not count yet.
    final now = old.where((o) => !_later(o['validFrom'])).firstOrNull;
    String money(String k) => now?[k] == null ? '' : rupees(numOf(now![k]));
    return JobPage(
      title: 'Machine',
      actions: [
        if (may)
          PrimaryButton('Change the price', icon: Icons.edit_outlined,
              onPressed: () => open(context, _PricePage(product, now))),
        if (may)
          QuietButton(sold ? 'Stop selling it' : 'Sell it again',
              () => send(context,
                  done: sold ? 'Nobody can quote it now' : 'It can be quoted again',
                  (s) => s.post('/sales/products/${Uri.encodeComponent('${product['id']}')}/active',
                      {'isActive': !sold}))),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text('${product['name']}', style: AppText.pageTitle)),
        if (textOf(product['imageUrl']).startsWith('http')) ...[
          ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.network('${product['imageUrl']}', height: 170, fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink())),
          const SizedBox(height: 12),
        ],
        if (may) ...[
          RowGroup(children: [
            LinkRow(Icons.photo_camera_outlined,
                textOf(product['imageUrl']).isEmpty ? 'Add a picture' : 'Change the picture',
                'It helps the team show it', onTap: () =>
                    _picture(context, product, textOf(product['imageUrl']).isNotEmpty)),
            LinkRow(Icons.delete_outline_rounded, 'Delete this machine', 'Only when nobody used it',
                tone: Tone.red, onTap: () async {
              if (await sure(context, 'Delete ${product['name']}?',
                      'If it is in a lead or quotation, stop selling it instead.', 'Delete') &&
                  context.mounted) {
                await send(context, close: true, done: '${product['name']} deleted',
                    (s) => s.delete('/sales/products/${Uri.encodeComponent('${product['id']}')}'));
              }
            }),
          ]),
          const SizedBox(height: 12),
        ],
        if (!sold) ...[
          const Notice(Icons.block_rounded,
              'Not sold now. It is not offered in new leads and quotations.', tone: Tone.amber),
          const SizedBox(height: 12),
        ],
        if (now == null)
          const Nothing('No price yet', 'It cannot be quoted until it has one')
        else
          FactCard([
            ('Price', money('standardPrice')),
            ('Lowest', money('minPrice')),
            ('Highest', money('maxPrice')),
            ('Insurance', money('insuranceAmount')),
            ('Registration', money('registrationAmount')),
          ]),
        if (old.isNotEmpty) ...[
          const GroupTitle('How the price changed'),
          RowGroup(indent: 66, children: [
            for (final o in old)
              CompactRow(
                  leading: const IconTile(Icons.sell_outlined, tone: Tone.grey, size: 40),
                  title: rupees(numOf(o['standardPrice'])),
                  text: [
                    '${_later(o['validFrom']) ? 'starts' : 'from'} ${plainDate(o['validFrom'])}',
                    if (o['setByName'] != null) '${o['setByName']}',
                    if (textOf(o['note']).isNotEmpty) '${o['note']}',
                  ].join(', ')),
          ]),
        ],
      ],
    );
  }
}

class _PricePage extends StatefulWidget {
  const _PricePage(this.product, this.now);
  final Json product;
  final Json? now;
  @override
  State<_PricePage> createState() => _PricePageState();
}

class _PricePageState extends State<_PricePage> {
  late final _boxes = {
    for (final k in ['standardPrice', 'minPrice', 'maxPrice', 'insuranceAmount', 'registrationAmount'])
      k: TextEditingController(
          text: widget.now?[k] == null ? '' : groupDigits('${numOf(widget.now![k]).round()}')),
  };
  final _why = TextEditingController();
  DateTime _from = SampleModel.today;

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    int? at(String k) => moneyIn(_boxes[k]!);
    final price = at('standardPrice'), low = at('minPrice'), high = at('maxPrice');
    final wrong = price == null || low == null || high == null
        ? null
        : low > price
            ? 'The lowest price is above the price.'
            : high < price ? 'The highest price is below the price.' : null;
    final ready = price != null && low != null && high != null && wrong == null;
    Widget box(String k, String label, [String? help]) => LabelField(label, _boxes[k]!,
        money: true, help: help, onChanged: () => setState(() {}));
    return JobPage(
      title: 'Change the price',
      actions: [
        PrimaryButton('Save new price', icon: Icons.check_rounded,
            onPressed: !ready
                ? null
                : () => send(context, close: true,
                    done: 'Price saved. It counts from ${_dayWord(_from)}.',
                    (s) => s.post('/sales/products/${widget.product['id']}/price', {
                          for (final k in _boxes.keys) k: at(k),
                          'validFrom': isoDay(_from),
                          'note': _why.text.trim().isEmpty ? null : _why.text.trim(),
                        }))),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text('${widget.product['name']}', style: AppText.pageTitle)),
        if (wrong != null) Notice(Icons.error_outline_rounded, wrong, tone: Tone.red),
        box('standardPrice', 'Price before tax'),
        box('minPrice', 'Lowest price', 'The sales team cannot go below this.'),
        box('maxPrice', 'Highest price'),
        box('insuranceAmount', 'Insurance (optional)'),
        box('registrationAmount', 'Registration (optional)'),
        _FromDay(_from, onChanged: (d) => setState(() => _from = d)),
        LabelField('Why does it change? (optional)', _why),
      ],
    );
  }
}

bool _later(Object? day) => day != null && dayOf(day).isAfter(SampleModel.today);
String _dayWord(DateTime d) => d == SampleModel.today ? 'today' : plainDate(isoDay(d));

class _FromDay extends StatelessWidget {
  const _FromDay(this.day, {required this.onChanged});
  final DateTime day;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) => PickField(
      'Starts from', day == SampleModel.today ? 'Today' : plainDate(isoDay(day)),
      icon: Icons.event_outlined, onTap: () async {
        final d = await pickDay(context, now: day);
        if (d != null) onChanged(d);
      });
}

class _GstPage extends StatefulWidget {
  const _GstPage(this.kinds);
  final Set<String> kinds;
  @override
  State<_GstPage> createState() => _GstPageState();
}

class _GstPageState extends State<_GstPage> {
  final _rate = TextEditingController(), _why = TextEditingController();
  DateTime _from = SampleModel.today;

  /// Null is every machine.
  String? _kind;

  @override
  void dispose() {
    _rate.dispose();
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final may = SampleScope.of(context).may('sales.manage_gst');
    final rate = double.tryParse(_rate.text);
    final ready = rate != null && rate <= 100 && _why.text.trim().isNotEmpty;
    return JobPage(
      title: 'GST',
      actions: [
        if (may)
          PrimaryButton('Save GST', icon: Icons.check_rounded,
              onPressed: !ready
                  ? null
                  : () => send(context, close: true,
                      done: 'GST${_kind == null ? '' : ' for $_kind'} is ${_rate.text}% from ${_dayWord(_from)}',
                      (s) => s.post('/sales/gst-rates', {
                            'ratePercent': rate, 'category': _kind, 'validFrom': isoDay(_from),
                            'reason': _why.text.trim(),
                          }))),
      ],
      children: [
        if (may) ...[
          LabelField('New rate, in percent', _rate, number: true, onChanged: () => setState(() {}),
              help: 'New quotations start with it. Old ones do not change.'),
          PickField('For which machines?', _kind ?? 'All machines', onTap: () async {
            final k = await pickOne(context, 'For which machines?', [
              const Choice('', 'All machines', '', Icons.done_all_rounded),
              for (final k in widget.kinds)
                Choice(k, 'Only $k', '', Icons.precision_manufacturing_outlined),
            ]);
            if (k != null) setState(() => _kind = k.value.isEmpty ? null : k.value);
          }),
          _FromDay(_from, onChanged: (d) => setState(() => _from = d)),
          LabelField('Why does it change?', _why, onChanged: () => setState(() {})),
        ],
        const GroupTitle('Rates until now'),
        Loaded(
            load: (s) async => rowsOf(await s.get('/sales/gst-rates')),
            builder: (context, rates) => RowGroup(indent: 66, children: [
                  for (final r in rates)
                    CompactRow(
                        leading: const IconTile(Icons.percent_rounded, tone: Tone.amber, size: 40),
                        title: '${numOf(r['ratePercent'])}%'
                            '${r['category'] == null ? '' : ', only ${r['category']}'}',
                        text: '${_later(r['validFrom']) ? 'starts' : 'from'} ${plainDate(r['validFrom'])}, ${textOf(r['changedByName'])}'
                            '${textOf(r['reason']).isEmpty ? '' : ', ${r['reason']}'}'),
                ])),
      ],
    );
  }
}

// ---- Finance paperwork ----

/// Registration and invoice of every deal.
class PaperworkPage extends StatefulWidget {
  const PaperworkPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<PaperworkPage> createState() => _PaperworkPageState();
}

const _paperSteps = {
  'pending': 'Nothing done yet', 'registration_done': 'Registered',
  'invoice_done': 'Invoice made', 'completed': 'All done',
};

/// Papers done and the money matched, or the deal won already.
bool _ticketDone(Json t) =>
    t['closed_at'] != null ||
    t['paperwork_status'] == 'completed' &&
        (t['payment_status'] == 'reconciled' || t['lead_status'] == 'closed_won');

String _ticketText(Json t) => t['paperwork_status'] == 'completed' && !_ticketDone(t)
    ? t['payment_status'] == 'pending' ? 'Waiting for the payment' : 'Payment to match'
    : _paperSteps[t['paperwork_status']]!;

class _PaperworkPageState extends State<PaperworkPage> {
  int _part = 0;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Paperwork',
        subtitle: 'Registration first, then the invoice',
        onHelp: widget.onHelp,
        children: [
          Loaded(
              load: (s) async => rowsOf(await s.get('/sales/finance/tickets?includeClosed=true')),
              builder: (context, all) {
                final parts = [
                  all.where((t) => !_ticketDone(t)).toList(),
                  all.where(_ticketDone).toList(),
                ];
                return Parts([
                  Segments([('To do', parts[0].length), ('Done', parts[1].length)],
                      index: _part, onTap: (i) => setState(() => _part = i)),
                  const SizedBox(height: 10),
                  if (parts[_part].isEmpty)
                    const Nothing('Nothing here', 'Deals show up when Sales hands them over')
                  else
                    RowGroup(indent: 66, children: [
                      for (final t in parts[_part])
                        LinkRow(Icons.receipt_long_outlined, '${t['customer_name']}',
                            '${_ticketText(t)}, ${shortRupees(numOf(t['deal_value']))}',
                            tone: _ticketDone(t) ? Tone.green : Tone.amber,
                            onTap: () => open(context, _TicketPage(t))),
                    ]),
                ]);
              }),
        ],
      );
}

class _TicketPage extends StatefulWidget {
  const _TicketPage(this.ticket);
  final Json ticket;
  @override
  State<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<_TicketPage> {
  late final _number = TextEditingController(text: textOf(widget.ticket['registration_number']));
  late final _invoice = TextEditingController(text: textOf(widget.ticket['invoice_number']));
  late final _bank = TextEditingController(text: textOf(widget.ticket['bank_reference_number']));

  /// Saved just now. Saving it twice changes nothing on the server.
  bool _hasAdvance = false;

  @override
  void dispose() {
    _number.dispose();
    _invoice.dispose();
    _bank.dispose();
    super.dispose();
  }

  /// The payment first, then the match, as the website does. A match that
  /// fails leaves the payment saved and is offered again.
  Future<void> _pay(Json t) async {
    var matched = true;
    final name = '${t['customer_name']}', at = '/sales/finance/tickets/${t['id']}';
    final ok = await send(context, close: true, (s) async {
      await s.post('$at/payment', {'bankReferenceNumber': _bank.text.trim()});
      try {
        await s.post('$at/reconcile', const {});
      } on ApiProblem {
        matched = false;
      }
    });
    if (ok && mounted) {
      showNote(context, matched ? '$name: paid and matched' : '$name: payment saved, match it next');
    }
  }

  Future<void> _advance(Json t) async {
    if (await sure(context, 'Is everything here?',
            'The purchase order, the advance and the bank papers. Sales sees this on the lead.',
            'Yes, all here') &&
        mounted) {
      final ok = await send(context, done: '${t['customer_name']}: saved on the lead',
          (s) => s.post('/sales/leads/${t['lead_id']}/visit-stages/stage_3',
              const {'note': 'PO, advance and bank papers confirmed'}));
      if (ok && mounted) setState(() => _hasAdvance = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket, keys = _paperSteps.keys.toList();
    final at = keys.indexOf('${t['paperwork_status']}');
    final next = at + 1 < keys.length ? keys[at + 1] : null;
    final ready = switch (next) {
      'registration_done' => _number.text.trim().isNotEmpty,
      'invoice_done' => _number.text.trim().isNotEmpty && _invoice.text.trim().isNotEmpty,
      _ => next != null,
    };
    final money = next == null && !_ticketDone(t) ? t['payment_status'] : null;
    return JobPage(
      title: 'Paperwork',
      actions: [
        if (next != null)
          PrimaryButton(
              switch (next) {
                'registration_done' => 'Save the registration',
                'invoice_done' => 'Save the invoice',
                _ => 'Everything is done',
              },
              icon: Icons.check_rounded,
              onPressed: !ready
                  ? null
                  : () => send(context, close: true, done: '${t['customer_name']}: saved',
                      (s) => s.post('/sales/finance/tickets/${t['id']}/paperwork', {
                            'paperworkStatus': next,
                            'registrationNumber': _number.text.trim(),
                            'invoiceNumber':
                                _invoice.text.trim().isEmpty ? null : _invoice.text.trim(),
                          }))),
        if (money == 'pending')
          PrimaryButton('Save the payment', icon: Icons.check_rounded,
              onPressed: _bank.text.trim().isEmpty ? null : () => _pay(t)),
        if (money == 'payment_received')
          PrimaryButton('Match with the bank', icon: Icons.check_rounded,
              onPressed: () => send(context, close: true, done: '${t['customer_name']}: all done',
                  (s) => s.post('/sales/finance/tickets/${t['id']}/reconcile', const {}))),
        if (!_hasAdvance && t['lead_status'] == 'finance_handoff' && t['payment_status'] == 'pending')
          QuietButton('Purchase order and advance are here', () => _advance(t)),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text('${t['customer_name']}', style: AppText.pageTitle)),
        RowGroup(indent: 66, children: [
          for (final (i, k) in keys.indexed)
            if (i > 0)
              CompactRow(
                  leading: IconTile(i <= at ? Icons.check_rounded : Icons.circle_outlined,
                      tone: i <= at ? Tone.green : i == at + 1 ? Tone.amber : Tone.grey, size: 40),
                  title: _paperSteps[k]!,
                  text: i <= at ? 'Done' : i == at + 1 ? 'This is next' : 'Later'),
        ]),
        const SizedBox(height: 16),
        if (next == 'registration_done' || next == 'invoice_done')
          LabelField('Registration number', _number, capitals: true,
              onChanged: () => setState(() {})),
        if (next == 'invoice_done')
          LabelField('Invoice number', _invoice, capitals: true, onChanged: () => setState(() {})),
        if (money == 'pending')
          LabelField('Bank reference number', _bank, capitals: true,
              help: 'From the bank statement. It shows that the full payment came.',
              onChanged: () => setState(() {})),
        FactCard([
          ('Value', rupees(numOf(t['deal_value']))),
          ('Dealership', textOf(t['dealership'])),
          ('Sold by', textOf(t['sales_employee_name'])),
          if (at > 0) ('Registration', textOf(t['registration_number'])),
          if (at > 1) ('Invoice', textOf(t['invoice_number'])),
          if (textOf(t['bank_reference_number']).isNotEmpty)
            ('Bank reference', textOf(t['bank_reference_number'])),
        ]),
      ],
    );
  }
}
