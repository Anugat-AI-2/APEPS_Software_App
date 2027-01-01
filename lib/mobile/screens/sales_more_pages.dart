import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
import '../task_words.dart';
import '../theme.dart';
import '../widgets.dart';
import 'task_pages.dart';

/// Bars with their number beside them: one measure, one colour.
class NumberBars extends StatelessWidget {
  const NumberBars(this.rows, {super.key});

  /// Name, the number in words, and how long the bar is.
  final List<(String, String, num)> rows;
  @override
  Widget build(BuildContext context) {
    final most = rows.fold<num>(0, (a, r) => a > r.$3 ? a : r.$3);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Parts([
        for (final (name, value, size) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Parts([
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(name, style: AppText.row)),
                const SizedBox(width: 8),
                Text(value, style: AppText.row),
              ]),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: most == 0 ? 0 : (size / most).clamp(0, 1).toDouble(),
                  child: Container(
                      height: 10,
                      decoration: const BoxDecoration(
                          color: AppColors.blue,
                          borderRadius: BorderRadius.horizontal(right: Radius.circular(4)))),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// Sales in numbers: your own, your team's, or one dealership's.
class SalesNumbersPage extends StatefulWidget {
  const SalesNumbersPage({super.key, required this.onHelp, this.unit});
  final VoidCallback onHelp;

  /// One dealership only, when it is opened from its row in Analytics.
  final Choice<String>? unit;
  @override
  State<SalesNumbersPage> createState() => _SalesNumbersPageState();
}

class _SalesNumbersPageState extends State<SalesNumbersPage> {
  late Choice<String>? _unit = widget.unit;
  Choice<String>? _person;

  @override
  Widget build(BuildContext context) {
    final role = SampleScope.of(context).role;
    final all = role == AppRole.ceo || role == AppRole.admin;
    final own = role == AppRole.salesManager || role == AppRole.coordinator;
    return CompactPage(
      title: widget.unit?.title ?? 'Sales numbers',
      subtitle: widget.unit != null ? 'Only this dealership' : own ? 'How your own leads are doing' : 'By dealership and by person',
      onHelp: widget.onHelp,
      children: [
        if (all && widget.unit == null)
          PickField('Dealership', _unit?.title, hint: 'All dealerships', onTap: () async {
            final org = await ask(context, '/org');
            if (org == null || !context.mounted) return;
            final u = await pickOne(context, 'Which dealership?', [
              const Choice('', 'All dealerships', '', Icons.apartment_rounded),
              for (final u in rowsOf(org['units']))
                Choice('${u['id']}', '${u['name']}', '', Icons.storefront_rounded),
            ]);
            if (u != null) {
              setState(() {
                _unit = u.value.isEmpty ? null : u;
                _person = null;
              });
            }
          }),
        if (_person != null)
          PickField('Person', _person!.title, onTap: () => setState(() => _person = null),
              icon: Icons.close_rounded),
        Loaded(
            about: (_unit?.value, _person?.value),
            load: (s) async => await s.get('/sales/dashboard${_ask()}') as Json,
            builder: (context, d) => _numbers(context, d, own)),
      ],
    );
  }

  String _ask() {
    final ask = [
      if (_unit != null) 'unitId=${_unit!.value}',
      if (_person != null) 'employeeId=${_person!.value}',
    ].join('&');
    return ask.isEmpty ? '' : '?$ask';
  }

  Widget _numbers(BuildContext context, Json d, bool own) {
    final t = d['totals'] as Json, v = d['value'] as Json, won = d['conversion'] as Json;
    final heat = d['temperature'] as Json, from = d['bySource'] as Json;
    final sold = rowsOf(d['soldByMonth']), models = rowsOf(d['topModels']);
    final people = rowsOf(d['byEmployee']), lost = rowsOf(d['unconvertedReasons']);
    if (numOf(t['totalLeads']) == 0) {
      return const Nothing('No leads here yet', 'Numbers show up with the first lead',
          icon: Icons.bar_chart_rounded);
    }
    return Parts([
      HeroCard('Orders won', '₹${numOf(v['wonCr'])} Cr', icon: Icons.emoji_events_outlined, facts: [
        ('${t['closedWon']}', 'won'),
        ('${t['closedLost']}', 'lost'),
        ('${numOf(won['overallRatePct'])}%', 'of leads won'),
      ]),
      const SizedBox(height: 8),
      HeroCard('Still open', '₹${numOf(v['openCr'])} Cr', tone: 1, facts: [
        ('${t['openLeads']}', 'open leads'),
        ('${t['totalVisits']}', 'visits'),
      ]),
      if (numOf(v['staleLeads']) > 0) ...[
        const SizedBox(height: 10),
        Notice(Icons.hourglass_bottom_rounded,
            '${v['staleLeads']} open ${numOf(v['staleLeads']) == 1 ? 'lead has' : 'leads have'} not moved for long.',
            tone: Tone.amber),
      ],
      const GroupTitle('How far leads get'),
      NumberBars([
        for (final f in rowsOf(d['funnel']))
          ('${f['label']}', '${f['leadsReached']}', numOf(f['leadsReached'])),
      ]),
      const GroupTitle('How interested open leads are'),
      NumberBars([
        for (final (k, name) in const [('hot', 'Hot'), ('warm', 'Warm'), ('cold', 'Cold')])
          (name, '${heat[k]}', numOf(heat[k])),
      ]),
      if (sold.isNotEmpty) ...[
        const GroupTitle('Machines sold each month'),
        NumberBars([
          for (final m in sold)
            (monthName(DateTime.parse('${m['month']}-01')),
              '${m['units']}, ${shortRupees(numOf(m['amountRupees']))}', numOf(m['units'])),
        ]),
      ],
      if (models.isNotEmpty) ...[
        const GroupTitle('Sold most'),
        NumberBars([for (final m in models) ('${m['model']}', '${m['units']}', numOf(m['units']))]),
      ],
      const GroupTitle('Where leads come from'),
      NumberBars([
        for (final (k, name) in const [
          ('team', 'The sales team'), ('tender', 'Tenders'), ('management', 'Management'),
        ])
          (name, '${from[k]}', numOf(from[k])),
      ]),
      if (lost.isNotEmpty) ...[
        const GroupTitle('Why leads were lost'),
        NumberBars([for (final r in lost) ('${r['reason']}', '${r['count']}', numOf(r['count']))]),
      ],
      if (!own && _person == null && people.isNotEmpty) ...[
        const GroupTitle('By person'),
        RowGroup(indent: 66, children: [
          for (final p in people)
            LinkRow(Icons.person_rounded, '${p['employeeName']}',
                '${p['closedWon']} of ${p['totalLeads']} leads won, ${p['visits']} visits',
                leading: Monogram('${p['employeeName']}', size: 40),
                onTap: () => setState(() =>
                    _person = Choice('${p['employeeId']}', '${p['employeeName']}'))),
        ]),
      ],
    ]);
  }
}

/// Who works in one department, and how their work stands.
class DepartmentPage extends StatelessWidget {
  const DepartmentPage(this.id, this.name, {super.key});
  final String id, name;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return JobPage(title: name, actions: const [], children: [
      Loaded(
          load: (s) async => (
                await s.get('/org') as Json,
                model.may('tasks.read_all')
                    ? rowsOf(await s.get('/tasks?view=all&limit=200')) : const <Json>[],
              ),
          builder: (context, data) {
            final (org, all) = data;
            final also = {
              for (final p in rowsOf(org['positions'])) if (p['departmentId'] == id) p['personId'],
            };
            final people = [
              for (final p in rowsOf(org['people']))
                if (p['departmentId'] == id || also.contains(p['id'])) p,
            ];
            if (people.isEmpty) {
              return const Nothing('Nobody works here yet',
                  'The administrator puts people in a department', icon: Icons.groups_outlined);
            }
            List<Json> of(Object? who) => all.where((t) => t['assigneeId'] == who).toList();
            final work = [for (final p in people) ...of(p['id'])];
            int open_(List<Json> l) => l.where((t) => !taskOver(t['status'])).length;
            int late_(List<Json> l) =>
                l.where((t) => t['isOverdue'] == true && !taskOver(t['status'])).length;
            return Parts([
              FactCard([
                ('People', '${people.length}'),
                if (model.may('tasks.read_all')) ...[
                  ('Tasks to do', '${open_(work)}'),
                  ('Late', '${late_(work)}'),
                  ('Finished', '${work.where((t) => t['status'] == 'closed').length}'),
                ],
              ]),
              const GroupTitle('Who works here'),
              RowGroup(indent: 66, children: [
                for (final p in people)
                  CompactRow(
                      leading: Monogram('${p['name']}', size: 40),
                      title: '${p['name']}',
                      text: [
                        roleName('${p['role']}'),
                        if (open_(of(p['id'])) case final n when n > 0) '$n to do',
                        if (late_(of(p['id'])) case final n when n > 0) '$n late',
                      ].join(', ')),
              ]),
            ]);
          }),
    ]);
  }
}

/// Visits that were approved or sent back, with what was written each time.
class CheckedVisitsPage extends StatefulWidget {
  const CheckedVisitsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<CheckedVisitsPage> createState() => _CheckedVisitsPageState();
}

class _CheckedVisitsPageState extends State<CheckedVisitsPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final desk = SampleScope.of(context).may('sales.verify_visit_gm') ? 'gm' : 'hr';
    return CompactPage(
      title: 'Checked visits',
      subtitle: 'The last 100, newest first',
      onHelp: widget.onHelp,
      children: [
        SearchField(hint: 'Find a customer or person', onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 10),
        Loaded(
            load: (s) async => rowsOf(await s.get('/sales/visits/verification/$desk?history=1')),
            builder: (context, all) {
              final found = all
                  .where((v) => '${v['customerName']} ${v['employeeName']}'.toLowerCase().contains(_query))
                  .toList();
              return found.isEmpty
                  ? const Nothing('No visits here', 'Visits show up once they are checked')
                  : Parts([
                      if (_query.isEmpty) ...[
                        HeroCard('Checked', '${all.length}', icon: Icons.fact_check_outlined, facts: [
                          ('${all.where((v) => v['${desk}VerificationStatus'] == 'approved').length}',
                              'approved'),
                          ('${all.where((v) => v['${desk}VerificationStatus'] != 'approved').length}',
                              'sent back'),
                        ]),
                        const SizedBox(height: 10),
                      ],
                      RowGroup(indent: 66, children: [
                      for (final v in found)
                        if ('${v['${desk}VerificationStatus']}' == 'approved' case final yes)
                          LinkRow(yes ? Icons.check_rounded : Icons.undo_rounded, '${v['customerName']}',
                              '${v['employeeName']}, ${momentText(v['visitedAt'])}'
                              '${yes ? '' : ', sent back'}',
                              tone: yes ? Tone.green : Tone.amber,
                              onTap: () => open(context, _CheckedVisit(v))),
                      ]),
                    ]);
            }),
      ],
    );
  }
}

class _CheckedVisit extends StatelessWidget {
  const _CheckedVisit(this.visit);
  final Json visit;
  @override
  Widget build(BuildContext context) {
    final v = visit;
    String said(Object? s) => switch (s) {
          'approved' => 'Yes', 'rejected' => 'Sent back', 'pending' => 'Not yet', _ => textOf(s),
        };
    return JobPage(
      title: 'Visit',
      actions: [
        if (SampleScope.of(context).may('sales.verify_visit_gm') && v['gmVerificationStatus'] == 'approved' &&
            v['hrVerificationStatus'] != 'approved')
          QuietButton('Let them correct the report', () async {
            final why = await askReason(context,
                title: 'What must they correct?',
                text: '${v['employeeName']} can change the report. Then you check it again.',
                button: 'Open it again',
                reasons: const ['Details are missing', 'Wrong person met', 'Wrong machine written']);
            if (why != null && context.mounted) {
              await send(context, close: true, done: '${v['employeeName']} can correct it now',
                  (s) => s.post('/sales/visits/${v['visitId']}/reopen-report', {'reason': why}));
            }
          }),
      ],
      children: [
        Text('${v['customerName']}', style: AppText.pageTitle),
        const SizedBox(height: 12),
        FactCard([
          ('Visited by', textOf(v['employeeName'])),
          ('When', momentText(v['visitedAt'])),
          ('Where', textOf(v['placeName'])),
          ('Met', textOf(v['personMet'])),
          ('What was said', textOf(v['remarks'])),
          ('GM', said(v['gmVerificationStatus'])),
          ('HR', said(v['hrVerificationStatus'])),
          ('Note', textOf(v['gmNote'] ?? v['hrNote'])),
        ]),
        if (v['flagged'] == true) ...[
          const SizedBox(height: 10),
          Notice(Icons.wrong_location_outlined, textOf(v['flagReason']), tone: Tone.amber),
        ],
        Loaded(
            load: (s) async => rowsOf(await s.get('/sales/visits/${v['visitId']}/report-versions')),
            builder: (context, old) => old.length < 2
                ? const SizedBox.shrink()
                : Parts([
                    const GroupTitle('What was written each time'),
                    RowGroup(indent: 66, children: [
                      for (final r in old)
                        CompactRow(
                            leading: const IconTile(Icons.edit_note_rounded, tone: Tone.grey, size: 40),
                            title: textOf(r['remarks']).isEmpty ? 'No remark' : '${r['remarks']}',
                            text: '${textOf(r['personMet'])}, ${momentText(r['writtenAt'])}'),
                    ]),
                  ])),
      ],
    );
  }
}

/// The four steps of every sale, and how much each one counts.
class SalesStepsPage extends StatelessWidget {
  const SalesStepsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  static const _who = [
    'The Sales Manager does this', 'The Sales Manager does this',
    'Finance does this', 'Done when Finance has the payment',
  ];
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'How selling works',
        subtitle: 'The four steps of every lead',
        onHelp: onHelp,
        children: [
          Loaded(
              load: (s) async => rowsOf(await s.get('/sales/visit-stages')),
              builder: (context, steps) => steps.isEmpty
                  ? const Nothing('No steps yet', 'They are set up with your company')
                  : Parts([
                      for (final (i, s) in steps.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        HeroCard('Step ${i + 1}', '${s['label']}',
                            tone: const [0, 1, 4, 3][i.clamp(0, 3)],
                            note: _who[i.clamp(0, 3)],
                            leading: CircleAvatar(
                                radius: 27,
                                backgroundColor: Colors.white,
                                child: Text('${s['weightPct']}%', style: AppText.title))),
                      ],
                      if (SampleScope.of(context).may('sales.manage_workflow')) ...[
                        const SizedBox(height: 12),
                        QuietButton('Change names or percent', () => open(context, _EditSteps(steps))),
                      ],
                    ])),
          if (SampleScope.of(context).may('sales.approve_lead')) ...[
            const GroupTitle('New leads'),
            Loaded(
                load: (s) async => await s.get('/sales/leads/auto-approve') as Json,
                builder: (context, a) => RowGroup(children: [
                      SwitchListTile(
                          value: a['enabled'] == true,
                          activeTrackColor: AppColors.green,
                          contentPadding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
                          title: const Text('Approve new leads by itself', style: AppText.row),
                          subtitle: Text(
                              a['enabled'] == true
                                  ? 'New leads start at once. Nobody checks them.'
                                  : 'Each new lead waits in Approvals.',
                              style: AppText.meta),
                          onChanged: a['canChange'] != true
                              ? null
                              : (on) => send(context,
                                  done: on ? 'New leads start at once now' : 'You check each new lead now',
                                  (s) => s.patch('/sales/leads/auto-approve', {'enabled': on}))),
                    ])),
          ],
          const GroupTitle('Always true'),
          const Notice(Icons.lock_outline_rounded,
              'There are always four steps. A lead is won only after Finance has checked the payment.',
              tone: Tone.grey),
        ],
      );
}

class _EditSteps extends StatefulWidget {
  const _EditSteps(this.steps);
  final List<Json> steps;
  @override
  State<_EditSteps> createState() => _EditStepsState();
}

class _EditStepsState extends State<_EditSteps> {
  late final _names = [for (final s in widget.steps) TextEditingController(text: '${s['label']}')];
  late final _parts = [for (final s in widget.steps) TextEditingController(text: '${s['weightPct']}')];

  @override
  void dispose() {
    for (final c in [..._names, ..._parts]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _parts.fold(0, (s, c) => s + (int.tryParse(c.text) ?? 0));
    final named = _names.every((c) => RegExp('[A-Za-z].*[A-Za-z].*[A-Za-z]').hasMatch(c.text));
    void again() => setState(() {});
    return JobPage(
      title: 'Change the steps',
      actions: [
        PrimaryButton(
            !named ? 'Each step needs a name' : total == 100 ? 'Save the steps' : 'It adds up to $total, not 100',
            onPressed: !named || total != 100
                ? null
                : () => send(context, close: true, done: 'Steps saved',
                    (s) => s.post('/sales/visit-stages', {
                          'stages': [
                            for (final (i, x) in widget.steps.indexed)
                              {'stageKey': x['stageKey'], 'label': _names[i].text.trim(),
                                'weightPct': int.parse(_parts[i].text)},
                          ],
                        }))),
      ],
      children: [
        const Notice(Icons.info_outline_rounded, 'The four numbers must add up to 100.', tone: Tone.blue),
        for (var i = 0; i < _names.length; i++) ...[
          GroupTitle('Step ${i + 1}'),
          LabelField('Name', _names[i], lines: 2, onChanged: again),
          LabelField('Percent', _parts[i], number: true, onChanged: again),
        ],
      ],
    );
  }
}

/// Work that is late, and who to remind.
class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final all = model.role == AppRole.ceo;
    return CompactPage(
      title: 'Reminders',
      subtitle: 'Work that is late, by person',
      onHelp: onHelp,
      children: [
        Loaded(
            load: (s) async => rowsOf(
                await s.get('/tasks?view=${all ? 'all' : 'assigned_by_me'}&limit=100')),
            builder: (context, rows) {
              final open_ = rows
                  .where((t) => !const ['closed', 'cancelled'].contains(t['status']))
                  .toList();
              final late_ = open_.where((t) => t['isOverdue'] == true).toList();
              final soon = open_
                  .where((t) => t['isOverdue'] != true && t['deadlineDate'] != null &&
                      !dayOf(t['deadlineDate']).isAfter(SampleModel.inDays(1)))
                  .toList();
              return Parts([
                if (open_.isNotEmpty)
                  HeroCard('Late', '${late_.length}', icon: Icons.notifications_active_outlined, facts: [
                    ('${{for (final t in late_) t['assigneeName']}.length}', 'people late'),
                    ('${soon.length}', 'due soon'),
                    ('${open_.length}', 'open in all'),
                  ]),
                GroupTitle('Late', count: late_.length),
                if (late_.isEmpty)
                  const Nothing('Nothing is late', 'Late work shows up here', icon: Icons.check_rounded),
                for (final who in {for (final t in late_) '${t['assigneeName']}'}) ...[
                  _person(context, who, late_.where((t) => t['assigneeName'] == who).toList()),
                  const SizedBox(height: 10),
                ],
                if (soon.isNotEmpty) ...[
                  GroupTitle('Due today or tomorrow', count: soon.length),
                  RowGroup(indent: 66, children: [for (final t in soon) _task(context, t)]),
                ],
                const SizedBox(height: 12),
                const Notice(Icons.notifications_active_outlined,
                    'The app also reminds each person by itself when work is due.', tone: Tone.blue),
              ]);
            }),
      ],
    );
  }

  Widget _person(BuildContext context, String who, List<Json> tasks) => RowGroup(children: [
        CompactRow(
            leading: Monogram(who, size: 40),
            title: who,
            text: '${tasks.length} late',
            trailing: SmallButton('Remind', onPressed: () => _remind(context, who, tasks))),
        for (final t in tasks) _task(context, t),
      ]);

  Widget _task(BuildContext context, Json t) => LinkRow(
      Icons.task_alt_rounded, TaskWords.read(t['title']).title,
      [
        if (t['deadlineDate'] != null) 'due ${plainDate(t['deadlineDate'])}',
        if (t['isOverdue'] != true) '${t['assigneeName']}',
      ].join(', '),
      tone: t['isOverdue'] == true ? Tone.red : Tone.amber,
      onTap: () => open(context, TaskPage('${t['id']}')));

  Future<void> _remind(BuildContext context, String who, List<Json> tasks) async {
    // Whoever runs the app has everyone's number, a GM those of the team.
    final model = SampleScope.of(context);
    Json? p;
    if (tasks.first['assigneeId'] != null) {
      final from = model.may('users.manage')
          ? '/admin/users?includeInactive=false'
          : model.may('sales.set_targets') ? '/sales/team-users' : null;
      final people = from == null ? const [] : await ask(context, from);
      if (people == null || !context.mounted) return;
      p = rowsOf(people).where((p) => p['id'] == tasks.first['assigneeId']).firstOrNull;
    }
    messagePerson(context, who, p?['phone'] as String?,
        'Hello ${who.split(' ').first}, a reminder: ${tasks.map((t) => TaskWords.read(t['title']).title).join(', ')}.');
  }
}

/// Who to ask when the app itself does not work, and how to leave.
class SupportPage extends StatelessWidget {
  const SupportPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Contact support',
        subtitle: 'Monday to Saturday, 9 am to 7 pm',
        onHelp: onHelp,
        children: [
          RowGroup(indent: 66, children: [
            LinkRow(Icons.mail_outline_rounded, 'Write to support', 'support@apeps.hiralalgroup.com',
                onTap: () => openLink(context, 'mailto:support@apeps.hiralalgroup.com')),
            LinkRow(Icons.school_outlined, 'How to use the app', 'Short guides for every job',
                onTap: onHelp),
          ]),
          const GroupTitle('Your account'),
          RowGroup(indent: 66, children: [
            LinkRow(Icons.person_remove_outlined, 'Delete my account', 'And what happens with your data',
                tone: Tone.red, onTap: () => open(context, const DeleteAccountPage())),
          ]),
        ],
      );
}

class DeleteAccountPage extends StatelessWidget {
  const DeleteAccountPage({super.key});
  @override
  Widget build(BuildContext context) => JobPage(
        title: 'Delete my account',
        actions: [
          PrimaryButton('Write the email', icon: Icons.mail_outline_rounded,
              onPressed: () => openLink(context,
                  'mailto:privacy@hiralalgroup.com?subject=${Uri.encodeComponent('Delete my APEPS account')}'
                  '&body=${Uri.encodeComponent('My work email:\nMy employee ID:')}')),
        ],
        children: const [
          GroupTitle('How it works'),
          RowGroup(indent: 66, children: [
            CompactRow(
                leading: IconTile(Icons.mail_outline_rounded, size: 40),
                title: 'You write an email',
                text: 'To privacy@hiralalgroup.com, with your work email and employee ID'),
            CompactRow(
                leading: IconTile(Icons.verified_user_outlined, size: 40),
                title: 'They check it is you',
                text: 'Within 3 working days'),
            CompactRow(
                leading: IconTile(Icons.delete_outline_rounded, tone: Tone.red, size: 40),
                title: 'Your login stops',
                text: 'Your personal data is removed within 30 days'),
          ]),
          SizedBox(height: 12),
          Notice(Icons.info_outline_rounded,
              'Attendance, salary, payment and tender records are kept, because the law asks for them.',
              tone: Tone.amber),
        ],
      );
}
