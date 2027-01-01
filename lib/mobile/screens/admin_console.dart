import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'admin_people.dart';

/// "₹49,300" or "₹4,333.33".
String exactRupees(Object? v) {
  final n = numOf(v), whole = n.truncate();
  final paise = ((n - whole) * 100).round();
  return '₹${groupDigits('$whole')}${paise == 0 ? '' : '.${paise.toString().padLeft(2, '0')}'}';
}

/// The Administrator's first page: what waits, what is not set up yet, and
/// whether the app is being used.
class AdminHome extends StatelessWidget {
  const AdminHome({super.key});
  @override
  Widget build(BuildContext context) => Loaded(
      load: (s) => Future.wait([
            s.get('/admin/users?includeInactive=true'),
            s.get('/admin/users/seats'),
            s.get('/admin/users/role-requests?status=pending'),
            s.get('/org'),
            s.get('/admin/users/activity?limit=4'),
          ]),
      builder: (context, all) {
        final people = rowsOf(all[0]), seats = all[1] as Json, units = rowsOf((all[3] as Json)['units']);
        final on = people.where((p) => p['isActive'] == true && !isWaiting(p)).toList();
        final waiting = people.where((p) => p['isActive'] == true && isWaiting(p)).length;
        final used = on.where(usedThisWeek).length, asked = rowsOf(all[2]).length;
        final never = on.where((p) => p['lastSeenAt'] == null).length;
        final noBoss = on
            .where((p) => p['managerId'] == null &&
                !const ['ceo', 'admin', 'administrator'].contains(p['role']))
            .length;
        final noPhone = on.where((p) => textOf(p['phone']).isEmpty).length;
        final taken = numOf(seats['used']), limit = numOf(seats['limit']);
        void to(AppPage p) => openPage(context, p);
        final needs = [
          if (waiting > 0)
            LinkRow(Icons.work_outline_rounded, 'Give ${peopleText(waiting)} a job role',
                'They cannot see anything until then', tone: Tone.amber,
                onTap: () => open(context, const GiveJobsPage())),
          if (asked > 0)
            LinkRow(Icons.how_to_vote_outlined, '$asked job ${asked == 1 ? 'change waits' : 'changes wait'}',
                'For the CEO to say yes', tone: Tone.amber,
                onTap: () => open(context, const JobChangesPage())),
          if (taken >= limit - 2)
            LinkRow(Icons.key_rounded, '$taken of $limit logins are taken', 'See the plan',
                tone: Tone.red, onTap: () => to(AppPage.plan)),
        ];
        final setup = [
          if (units.isEmpty)
            LinkRow(Icons.storefront_rounded, 'Add your dealerships', 'Staff are placed in them',
                onTap: () => to(AppPage.places)),
          if (noBoss > 0)
            LinkRow(Icons.account_tree_outlined, 'Give everyone a manager',
                '${peopleText(noBoss)} without one. Leave goes to the manager first.',
                onTap: () => open(context, const BossesPage())),
          if (noPhone > 0)
            LinkRow(Icons.phone_outlined, 'Add mobile numbers', '${peopleText(noPhone)} without one',
                onTap: () => to(AppPage.logins)),
          if (!on.any((p) => p['role'] == 'ceo'))
            LinkRow(Icons.stars_rounded, 'Name the CEO', 'The CEO approves job changes',
                onTap: () => to(AppPage.logins)),
        ];
        return Parts([
          StatRow([
            Stat('Logins', '$taken', ' / $limit', limit == 0 ? 0 : taken / limit, AppColors.blue,
                'in your plan', AppPage.logins),
            Stat('Used it', '$used', ' / ${on.length}', on.isEmpty ? 0 : used / on.length,
                AppColors.green, 'last 7 days', AppPage.logins),
            Stat('Places', '${units.length}', '', 1, AppColors.amber, 'dealerships', AppPage.places),
          ]),
          GroupTitle('Needs you', count: needs.length),
          if (needs.isEmpty)
            const Nothing('Nothing needs you now', 'New things show up here', icon: Icons.check_rounded)
          else
            RowGroup(indent: 66, children: needs),
          if (setup.isNotEmpty) ...[
            const GroupTitle('Finish setting up'),
            RowGroup(indent: 66, children: setup),
          ],
          const GroupTitle('Is the app being used?'),
          AppCard(
            child: Parts([
              for (final (name, id) in [
                for (final u in units) ('${u['name']}', '${u['id']}'), (centralTeam, ''),
              ])
                if (on.where((p) => textOf(p['unitId']) == id).toList() case final team
                    when team.isNotEmpty)
                  GoalRow(name, team.where(usedThisWeek).length, team.length),
              if (never > 0) Text('${peopleText(never)} never opened it.', style: AppText.meta),
            ]),
          ),
          if (rowsOf(all[4]).isNotEmpty) ...[
            GroupTitle('Changed lately', action: 'See all',
                onAction: () => open(context, const ActivityPage())),
            RowGroup(indent: 66, children: [
              for (final a in rowsOf(all[4]))
                CompactRow(leading: Monogram('${a['actorName']}', size: 40),
                    title: textOf(a['targetName']).isEmpty ? '${a['actorName']}' : '${a['targetName']}',
                    text: '${'${a['action']}'.split('.').last.replaceAll('_', ' ')} by ${a['actorName']}, '
                        '${momentText(a['at'])}'),
            ]),
          ],
        ]);
      });
}

// ---- Roles and permissions ----

const _kindsOfRight = {
  'sales': 'Sales', 'finance': 'Finance', 'hr': 'HR and leave', 'tasks': 'Tasks',
  'platform': 'The app itself',
};

class RolesPage extends StatelessWidget {
  const RolesPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Roles and permissions',
        subtitle: 'What each job may see and do',
        onHelp: onHelp,
        footer: PrimaryButton('New job role', icon: Icons.add_rounded,
            onPressed: () => open(context, const RolePage(null))),
        children: [
          Loaded(
              load: (s) async => rowsOf(await s.get('/admin/roles?includeInactive=true')),
              builder: (context, all) => Parts([
                for (final on in const [true, false])
                  if (all.where((r) => r['code'] != 'pending' && (r['isActive'] != false) == on).toList()
                      case final some when some.isNotEmpty) ...[
                    if (!on) const GroupTitle('Switched off'),
                    RowGroup(indent: 66, children: [
                      for (final r in some)
                        LinkRow(Icons.badge_outlined, jobName(r),
                            [
                              peopleText(numOf(r['activeUserCount'])),
                              '${(r['permissions'] as List).length} permissions',
                            ].join(', '),
                            tone: r['isActive'] == false ? Tone.grey : Tone.blue,
                            onTap: () => open(context, RolePage(r))),
                    ]),
                  ],
              ])),
        ],
      );
}

/// One job role, or a new one. Each permission is a switch.
class RolePage extends StatefulWidget {
  const RolePage(this.role, {super.key});
  final Json? role;
  @override
  State<RolePage> createState() => _RolePageState();
}

class _RolePageState extends State<RolePage> {
  late final _was = {for (final p in (widget.role?['permissions'] as List?) ?? const []) '$p'};
  late final _has = {..._was};
  final _name = TextEditingController(), _about = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.role, title = r == null ? 'New job role' : jobName(r);
    final model = SampleScope.of(context), at = '/admin/roles/${r?['code']}';
    final own = r != null && AppRole.fromCode('${r['code']}') == model.role;
    final changed = _has.length != _was.length || !_has.containsAll(_was);
    final people = numOf(r?['activeUserCount']), off = r?['isActive'] == false;
    return Loaded(
        page: title,
        load: (s) async => rowsOf(await s.get('/admin/roles/permissions')),
        builder: (context, all) => JobPage(
              title: title,
              actions: [
                if (r == null)
                  PrimaryButton('Create the role',
                      onPressed: _name.text.trim().isEmpty || _has.isEmpty
                          ? null
                          : () => send(context, close: true, done: '${_name.text.trim()} is ready to give',
                              (s) => s.post('/admin/roles', {
                                    'label': _name.text.trim(),
                                    if (_about.text.trim().isNotEmpty) 'description': _about.text.trim(),
                                    'permissions': _has.toList(),
                                  })))
                else if (!own)
                  PrimaryButton(changed ? 'Save for ${peopleText(people)}' : 'Nothing changed',
                      onPressed: !changed
                          ? null
                          : () => send(context, close: true, done: '$title saved',
                              (s) => s.patch(at, {'permissions': _has.toList()}))),
              ],
              children: [
                if (own)
                  const Notice(Icons.lock_outline_rounded,
                      'This is your own job, so you can only read it.', tone: Tone.grey)
                else if (r != null)
                  Notice(Icons.groups_outlined,
                      '${peopleText(people)} ${people == 1 ? 'has' : 'have'} this job. '
                      'A change works for them at once.', tone: Tone.blue),
                if (r == null) ...[
                  LabelField('Name of the job', _name, hint: 'Service Head',
                      onChanged: () => setState(() {})),
                  LabelField('What they do', _about, hint: 'Optional'),
                ],
                for (final MapEntry(key: kind, value: name) in _kindsOfRight.entries)
                  if (all.where((p) => p['category'] == kind).toList() case final rights
                      when rights.isNotEmpty) ...[
                    GroupTitle(name),
                    RowGroup(children: [
                      for (final p in rights)
                        SwitchListTile(
                            value: _has.contains('${p['code']}'),
                            activeTrackColor: AppColors.green,
                            contentPadding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
                            title: Text('${p['label']}', style: AppText.row),
                            subtitle: Text('${p['description']}', style: AppText.meta),
                            onChanged: own || off
                                ? null
                                : (on) => setState(() =>
                                    on ? _has.add('${p['code']}') : _has.remove('${p['code']}'))),
                    ]),
                  ],
                if (r != null && !own && r['isSystem'] != true) ...[
                  const SizedBox(height: 16),
                  QuietButton(off ? 'Switch this job on again' : 'Switch this job off',
                      () => send(context, close: true,
                          done: off ? 'It can be given again' : 'Nobody new can get it',
                          (s) => s.patch(at, {'isActive': off}))),
                  if (people == 0) ...[
                    const SizedBox(height: 8),
                    QuietButton('Delete this job', () async {
                      if (await sure(context, 'Delete $title?', 'Nobody has it now. It is gone for good.',
                              'Delete') && context.mounted) {
                        await send(context, close: true, done: '$title deleted', (s) => s.delete(at));
                      }
                    }),
                  ],
                ],
              ],
            ));
  }
}

// ---- Plan and bill ----

class PlanPage extends StatelessWidget {
  const PlanPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  static const _lines = {
    'infra': 'Servers', 'gps': 'Maps and place', 'storage': 'Storage', 'analytics': 'Analytics',
    'playStore': 'Play Store', 'email': 'Emails', 'whatsapp': 'WhatsApp', 'meetings': 'Meetings',
  };

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Plan and bill',
        subtitle: 'Logins you pay for, and what is used',
        onHelp: onHelp,
        children: [
          Loaded(
              load: (s) => Future.wait([
                    s.get('/admin/subscription'), s.get('/admin/usage'), s.get('/billing/invoices'),
                  ]),
              builder: (context, all) {
                final sub = all[0] as Json, plan = sub['plan'] as Json, use = all[1] as Json;
                final bills = rowsOf(all[2]);
                final changes = numOf((sub['billedPlan'] as Json?)?['people'] ?? plan['people']) !=
                    numOf(plan['people']);
                return Parts([
                  AppCard(
                    child: Parts([
                      Text('Plan for ${plan['people']} people', style: AppText.section),
                      Text('${exactRupees(plan['monthlyFixed'])} each month', style: AppText.body),
                      GoalRow('Logins taken', numOf(sub['used']), numOf(plan['people'])),
                      if (changes)
                        Text('You pay for it from ${plainDate(sub['nextCycleStart'])}.',
                            style: AppText.meta),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  RowGroup(indent: 66, children: [
                    if (sub['canChangePlan'] == true)
                      LinkRow(Icons.swap_vert_rounded, 'Change the plan', 'More or fewer people',
                          onTap: () => _change(context, sub))
                    else if (sub['next'] != null)
                      LinkRow(Icons.trending_up_rounded, 'Ask for more logins',
                          'For ${sub['next']['people']} people', onTap: () => send(context,
                              done: 'Asked. We will call you.',
                              (s) => s.post('/admin/users/seats/upgrade-request'))),
                  ]),
                  const GroupTitle('This bill so far'),
                  AppCard(
                    child: Parts([
                      Text('${plainDate(use['cycleStart'])} to ${plainDate(use['cycleEnd'])}, '
                          'day ${use['daysElapsed']} of ${use['billingDays']}', style: AppText.meta),
                      const SizedBox(height: 6),
                      for (final MapEntry(:key, value: name) in _lines.entries)
                        if (use[key] case final Json line)
                          SumRow(name, line['amount'] == null ? 'Not billed' : exactRupees(line['amount'])),
                      const Divider(height: 18, color: AppColors.wash),
                      SumRow('Total until today', exactRupees(use['total']), strong: true),
                    ]),
                  ),
                  const GroupTitle('Invoices'),
                  if (bills.isEmpty)
                    const Nothing('No invoices yet', 'One comes after each 30 days',
                        icon: Icons.receipt_long_outlined)
                  else
                    RowGroup(indent: 66, children: [
                      for (final b in bills)
                        LinkRow(Icons.receipt_long_outlined, exactRupees(b['amountInr']),
                            '${b['invoiceNo']}, ${plainDate(b['invoiceDate'])}, '
                            '${b['status'] == 'paid' ? 'paid' : 'to pay${b['dueDate'] == null ? '' : ' by ${plainDate(b['dueDate'])}'}'}',
                            tone: b['status'] == 'paid' ? Tone.green : Tone.amber,
                            onTap: b['hasPdf'] != true ? null : () async {
                              final at = await ask(context, '/billing/invoices/${b['id']}/download-url');
                              if (at != null && context.mounted) {
                                openLink(context, textOf(at['url'] ?? at['downloadUrl']));
                              }
                            }),
                    ]),
                ]);
              }),
        ],
      );

  Future<void> _change(BuildContext context, Json sub) async {
    final now = numOf(sub['plan']['people']);
    final p = await pickOne(context, 'Which plan?', [
      for (final p in rowsOf(sub['plans']))
        Choice(numOf(p['people']), 'For ${p['people']} people',
            '${exactRupees(p['monthlyFixed'])} each month${numOf(p['people']) == now ? ', yours now' : ''}',
            Icons.groups_rounded),
    ]);
    if (p == null || p.value == now || !context.mounted) return;
    if (!await sure(context, '${p.title}?', '${p.text}. You can use the new places at once.',
            'Change the plan') || !context.mounted) {
      return;
    }
    await send(context, done: 'The plan is ${p.title.toLowerCase()} now',
        (s) => s.put('/admin/subscription/plan', {'people': p.value}));
  }
}

// ---- Ask APEPS desk ----

class HelpDeskPage extends StatefulWidget {
  const HelpDeskPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<HelpDeskPage> createState() => _HelpDeskPageState();
}

class _HelpDeskPageState extends State<HelpDeskPage> {
  static const _status = {'open': 'New', 'in_progress': 'Looking into it', 'resolved': 'Solved'};
  static const _events = {
    'chat': 'Asked', 'blocked': 'Refused', 'rate_limited': 'Asked too often', 'error': 'Did not work',
    'action_proposed': 'Offered to do', 'action_confirmed': 'Said yes', 'action_done': 'Done',
    'action_dismissed': 'Said no', 'action_failed': 'Did not work', 'help_ticket': 'Asked a person',
    'ticket_updated': 'Request answered',
  };
  static const _logKinds = {
    'Everything': '', 'Asked': 'chat', 'Refused': 'blocked', 'Done': 'action_done',
    'Did not work': 'error',
  };
  int _part = 0, _days = 30;
  String _log = 'Everything';

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Ask APEPS desk',
        subtitle: 'What people asked for help with',
        onHelp: widget.onHelp,
        children: [
          Segments(const [('Requests', 0), ('Use', 0), ('Record', 0)],
              index: _part, onTap: (i) => setState(() => _part = i)),
          const SizedBox(height: 12),
          switch (_part) { 0 => _requests(), 1 => _use(), _ => _record() },
        ],
      );

  Widget _requests() => Loaded(
      key: const ValueKey('requests'),
      load: (s) async => rowsOf(await s.get('/assistant/admin/tickets')),
      builder: (context, all) => all.isEmpty
          ? const Nothing('No requests', 'Nothing is waiting for you')
          : Parts([
              for (final MapEntry(key: status, value: name) in _status.entries)
                if (all.where((t) => t['status'] == status).toList() case final rows
                    when rows.isNotEmpty) ...[
                  GroupTitle(name, count: status == 'resolved' ? 0 : rows.length),
                  RowGroup(indent: 66, children: [
                    for (final t in rows)
                      LinkRow(Icons.support_agent_rounded, '${t['message']}',
                          '${t['raisedBy']}, ${momentText(t['createdAt'])}',
                          leading: Monogram('${t['raisedBy']}', size: 40),
                          onTap: () => open(context, _TicketPage(t))),
                  ]),
                ],
            ]));

  Widget _use() => Parts([
        PillRow(const ['7 days', '30 days', '90 days'], selected: '$_days days',
            onTap: (t) => setState(() => _days = int.parse(t.split(' ').first))),
        const SizedBox(height: 10),
        Loaded(
            key: const ValueKey('use'),
            about: _days,
            load: (s) async => rowsOf(await s.get('/assistant/admin/usage?days=$_days')),
            builder: (context, all) => all.isEmpty
                ? const Nothing('Nobody has used it yet', 'Questions are counted here')
                : RowGroup(indent: 66, children: [
                    for (final u in all)
                      CompactRow(
                          leading: Monogram('${u['name']}', size: 40),
                          title: '${u['name']}',
                          text: '${roleName('${u['roleCode']}')}, last ${momentText(u['lastAt'])}'
                              '${numOf(u['actions']) > 0 ? ', ${u['actions']} things done' : ''}'
                              '${numOf(u['blocked']) > 0 ? ', ${u['blocked']} refused' : ''}',
                          trailing: Text('${u['prompts']} asked', style: AppText.row)),
                  ])),
      ]);

  Widget _record() => Parts([
        Loaded(
            key: const ValueKey('whole'),
            load: (s) async => await s.get('/assistant/admin/verify') as Json,
            builder: (context, v) => Notice(
                v['intact'] == true ? Icons.verified_user_outlined : Icons.gpp_bad_outlined,
                v['intact'] == true
                    ? 'All ${v['rows']} lines are as they were written. Nobody changed them.'
                    : 'Line ${v['firstBadId']} was changed or removed after it was written.',
                tone: v['intact'] == true ? Tone.green : Tone.red)),
        PillRow(_logKinds.keys.toList(), selected: _log, onTap: (t) => setState(() => _log = t)),
        const SizedBox(height: 10),
        Loaded(
            key: const ValueKey('record'),
            about: _log,
            load: (s) async => rowsOf(await s.get('/assistant/admin/log?limit=100'
                '${_logKinds[_log]!.isEmpty ? '' : '&event=${_logKinds[_log]}'}')),
            builder: (context, all) => all.isEmpty
                ? const Nothing('Nothing here', 'Try another list')
                : RowGroup(indent: 66, children: [
                    for (final r in all)
                      CompactRow(
                          leading: Monogram(textOf(r['name']).isEmpty ? '?' : '${r['name']}', size: 40),
                          title: textOf(r['promptPreview']).isEmpty
                              ? _events['${r['event']}'] ?? '${r['event']}'
                              : '"${r['promptPreview']}"',
                          text: '${r['name']}, ${(_events['${r['event']}'] ?? '').toLowerCase()}, '
                              '${momentText(r['at'])}'),
                  ])),
      ]);
}

class _TicketPage extends StatefulWidget {
  const _TicketPage(this.ticket);
  final Json ticket;
  @override
  State<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<_TicketPage> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _set(String status, String done) => send(context, close: true, done: done,
      (s) => s.patch('/assistant/admin/tickets/${widget.ticket['id']}', {
            'status': status,
            if (_reply.text.trim().isNotEmpty) 'note': _reply.text.trim(),
          }));

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket, open = t['status'] != 'resolved';
    return JobPage(
      title: 'Request',
      actions: [
        if (open)
          PrimaryButton('It is solved', icon: Icons.check_rounded,
              onPressed: () => _set('resolved', '${t['raisedBy']} has been told')),
        if (t['status'] == 'open')
          QuietButton('I am looking into it', () => _set('in_progress', 'Saved')),
      ],
      children: [
        RowGroup(children: [
          CompactRow(
              leading: Monogram('${t['raisedBy']}', size: 40),
              title: '${t['raisedBy']}',
              text: '${roleName('${t['roleCode']}')}, ${momentText(t['createdAt'])}'),
          Padding(padding: const EdgeInsets.all(14), child: Text('${t['message']}', style: AppText.title)),
        ]),
        const SizedBox(height: 14),
        if (open)
          LabelField('Your answer', _reply, lines: 3, help: 'They will see it. You can leave it empty.')
        else if (textOf(t['adminNote']).isNotEmpty)
          Notice(Icons.reply_rounded, '${t['adminNote']}', tone: Tone.green),
      ],
    );
  }
}

// ---- Test room ----

class TestRoomPage extends StatelessWidget {
  const TestRoomPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Test room',
        subtitle: 'The real app with made-up data',
        onHelp: onHelp,
        footer: PrimaryButton('Add a tester', icon: Icons.person_add_alt_1_rounded,
            onPressed: () => open(context, const _AddTester())),
        children: [
          Loaded(
              load: (s) async => await s.get('/test-env') as Json,
              builder: (context, room) {
                final units = rowsOf(room['units']), people = rowsOf(room['people']);
                Widget list(String title, bool standIn, String empty) => Parts([
                      GroupTitle(title, count: people.where((p) => p['standIn'] == standIn).length),
                      if (people.every((p) => p['standIn'] != standIn))
                        Nothing('Nobody yet', empty)
                      else
                        RowGroup(indent: 66, children: [
                          for (final p in people)
                            if (p['standIn'] == standIn)
                              LinkRow(Icons.person_rounded, '${p['name']}',
                                  '${p['roleLabel']}, ${p['unitName'] ?? centralTeam}'
                                  '${p['kind'] == 'staff' && !standIn ? ', can be anybody' : ''}',
                                  leading: Monogram('${p['name']}', size: 40),
                                  onTap: standIn ? null : () => _remove(context, p)),
                        ]),
                    ]);
                return Parts([
                  const Notice(Icons.visibility_off_outlined,
                      'Nobody at the company can see this data, and testers cannot see theirs.',
                      tone: Tone.blue),
                  if (room['datasetLoaded'] != true)
                    RowGroup(children: [
                      LinkRow(Icons.dataset_outlined, 'Fill it with sample work',
                          'Two dealerships, their staff and 40 leads', tone: Tone.amber,
                          onTap: () async {
                        if (await sure(context, 'Fill the test room?',
                                'It adds two test dealerships with machines, staff, 20 customers and '
                                '40 leads. This can be done once.', 'Fill it') && context.mounted) {
                          await send(context, done: 'The test room is ready',
                              (s) => s.post('/test-env/datasets/a'));
                        }
                      }),
                    ]),
                  list('Testers', false, 'Add one with their name and email'),
                  GroupTitle('Test dealerships', action: 'Add one', onAction: () => _addUnit(context)),
                  if (units.isEmpty)
                    const Nothing('No test dealership yet', 'Fill the room, or add one',
                        icon: Icons.storefront_rounded)
                  else
                    RowGroup(indent: 66, children: [
                      for (final u in units)
                        LinkRow(Icons.storefront_rounded, '${u['name']}',
                            '${peopleText(numOf(u['people']))}, ${u['machines']} machines',
                            onTap: () => _copy(context, u)),
                    ]),
                  list('Made-up staff', true, 'They come when you fill the room'),
                ]);
              }),
        ],
      );

  Future<void> _addUnit(BuildContext context) async {
    final name = await askWords(context, 'New test dealership', 'Name', 'Add it',
        help: 'It is shown with TEST in front.');
    if (name != null && context.mounted) {
      await send(context, done: 'TEST $name added', (s) => s.post('/test-env/units', {'name': name}));
    }
  }

  Future<void> _copy(BuildContext context, Json unit) async {
    final from = await ask(context, '/test-env/live-dealerships');
    if (from == null || !context.mounted) return;
    final u = await pickOne(context, 'Copy the machines of which dealership?', [
      for (final d in rowsOf(from))
        Choice('${d['id']}', '${d['name']}', 'The real list does not change', Icons.storefront_rounded),
    ]);
    if (u == null || !context.mounted) return;
    await send(context, done: 'Machines of ${u.title} copied',
        (s) => s.post('/test-env/units/${unit['id']}/copy-machines', {'fromUnitId': u.value}));
  }

  Future<void> _remove(BuildContext context, Json p) async {
    if (await sure(context, 'Remove ${p['name']}?', '${p['roleLabel']}, ${p['email']}. '
            'They cannot sign in any more. What they tested stays.', 'Remove') && context.mounted) {
      await send(context, done: '${p['name']} removed', (s) => s.delete('/test-env/people/${p['id']}'));
    }
  }
}

class _AddTester extends StatefulWidget {
  const _AddTester();
  @override
  State<_AddTester> createState() => _AddTesterState();
}

class _AddTesterState extends State<_AddTester> {
  static const _jobs = {
    'sales_manager': true, 'sales_executive': true, 'gm_sales': true, 'finance_manager': false,
    'finance_executive': false, 'hr_manager': false, 'ceo': false,
  };
  final _name = TextEditingController(), _email = TextEditingController();
  String _role = 'sales_manager';
  Choice<String>? _unit;
  bool _staff = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void again() => setState(() {});
    final needsPlace = _jobs[_role]!;
    final ready = _name.text.trim().isNotEmpty && _email.text.contains('@') &&
        (!needsPlace || _unit != null);
    return JobPage(
      title: 'Add a tester',
      actions: [
        PrimaryButton('Add and send the invite',
            onPressed: !ready
                ? null
                : () => send(context, close: true, done: '${_name.text.trim()} can test now',
                    (s) => s.post('/test-env/people', {
                          'name': _name.text.trim(), 'email': _email.text.trim(), 'role': _role,
                          if (needsPlace) 'unitId': _unit!.value, 'kind': _staff ? 'staff' : 'normal',
                        }))),
      ],
      children: [
        LabelField('Name', _name, onChanged: again),
        LabelField('Email', _email, email: true, onChanged: again,
            help: 'Not one that somebody at the company uses.'),
        PickField('Job role', roleName(_role), onTap: () async {
          final r = await pickOne(context, 'Which job do they test?', [
            for (final c in _jobs.keys) Choice(c, roleName(c), '', Icons.badge_outlined),
          ]);
          if (r != null) setState(() => _role = r.value);
        }),
        if (needsPlace)
          PickField('Test dealership', _unit?.title, onTap: () async {
            final room = await ask(context, '/test-env');
            if (room == null || !context.mounted) return;
            final units = rowsOf(room['units']);
            if (units.isEmpty) return showNote(context, 'Add a test dealership first.');
            final u = await pickOne(context, 'Which test dealership?', [
              for (final u in units) Choice('${u['id']}', '${u['name']}', '', Icons.storefront_rounded),
            ]);
            if (u != null) setState(() => _unit = u);
          }),
        const Text('What may they test?', style: AppText.row),
        const SizedBox(height: 8),
        PillRow(const ['Only this job', 'Every job'], selected: _staff ? 'Every job' : 'Only this job',
            onTap: (t) => setState(() => _staff = t == 'Every job')),
      ],
    );
  }
}

// ---- Releases ----

class ReleasesPage extends StatelessWidget {
  const ReleasesPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Releases',
        subtitle: 'New things are tried in the test room first',
        onHelp: onHelp,
        footer: PrimaryButton('Start a new release', icon: Icons.add_rounded,
            onPressed: () => open(context, const _NewRelease())),
        children: [
          Loaded(
              load: (s) async => await s.get('/releases') as Json,
              builder: (context, all) {
                final live = all['live'] as Json?, testing = rowsOf(all['testing']);
                final earlier = rowsOf(all['earlier']);
                return Parts([
                  const GroupTitle('Everyone uses'),
                  if (live != null) _card(context, live, false),
                  GroupTitle('In the test room', count: testing.length),
                  if (testing.isEmpty)
                    const Nothing('Nothing is being tested', 'Start a release to add something new',
                        icon: Icons.science_outlined),
                  for (final r in testing) ...[_card(context, r, true), const SizedBox(height: 10)],
                  if (earlier.isNotEmpty) ...[
                    GroupTitle('Before', action: 'Go back to ${earlier.first['version']}',
                        onAction: () async {
                      if (await sure(context, 'Go back to ${earlier.first['version']}?',
                              'Everyone gets the version before this one, at once.', 'Go back') &&
                          context.mounted) {
                        await send(context, done: 'Everyone uses ${earlier.first['version']} again',
                            (s) => s.post('/releases/switch-back'));
                      }
                    }),
                    RowGroup(indent: 66, children: [
                      for (final r in earlier)
                        CompactRow(
                            leading: const IconTile(Icons.history_rounded, tone: Tone.grey, size: 40),
                            title: '${r['version']}',
                            text: [textOf(r['title']), plainDate(r['rolledOutAt'])]
                                .where((t) => t.isNotEmpty).join(', ')),
                    ]),
                  ],
                ]);
              }),
        ],
      );

  Widget _card(BuildContext context, Json r, bool testing) => RowGroup(children: [
        CompactRow(
            leading: IconTile(testing ? Icons.science_outlined : Icons.rocket_launch_rounded,
                tone: testing ? Tone.amber : Tone.green, size: 40),
            title: '${r['version']}',
            text: textOf(r['title']).isEmpty ? 'No name' : '${r['title']}'),
        for (final s in rowsOf(r['switches']))
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Row(children: [
              const Icon(Icons.auto_awesome_outlined, size: 18, color: AppColors.inkMuted),
              const SizedBox(width: 10),
              Expanded(child: Text('${s['label']}', style: AppText.body)),
              Text(s['onForEveryone'] == true ? 'Everyone' : 'Testers', style: AppText.meta),
            ]),
          ),
        if (testing)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(children: [
              Expanded(
                  child: OutlinedButton(
                      onPressed: () => _feature(context, '${r['version']}'),
                      child: const Text('Add a feature', textAlign: TextAlign.center))),
              const SizedBox(width: 10),
              Expanded(
                  child: FilledButton(
                      onPressed: () async {
                        if (await sure(context, 'Give ${r['version']} to everyone?',
                                'Everybody at the company gets it at once. You can go back.',
                                'Give it to everyone') && context.mounted) {
                          await send(context, done: '${r['version']} is with everyone',
                              (s) => s.post('/releases/${r['version']}/roll-out'));
                        }
                      },
                      child: const Text('Give to all', textAlign: TextAlign.center))),
            ]),
          ),
      ]);

  Future<void> _feature(BuildContext context, String version) async {
    final name = await askWords(context, 'Add a feature', 'What does it do?', 'Add it',
        help: 'Testers get it at once. Everyone else after the release.');
    if (name == null || !context.mounted) return;
    final key = name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^[^a-z]+|_+$'), '');
    if (key.isEmpty) return showNote(context, 'Write it in English letters.');
    await send(context, done: 'Testers have it now', (s) => s.post('/releases/$version/switches',
        {'key': key.length > 60 ? key.substring(0, 60) : key, 'label': name}));
  }
}

class _NewRelease extends StatefulWidget {
  const _NewRelease();
  @override
  State<_NewRelease> createState() => _NewReleaseState();
}

class _NewReleaseState extends State<_NewRelease> {
  final _title = TextEditingController();
  bool _big = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => JobPage(
        title: 'New release',
        actions: [
          PrimaryButton('Start it in the test room',
              onPressed: () => send(context, close: true, done: 'The release is in the test room',
                  (s) => s.post('/releases', {
                        if (_title.text.trim().isNotEmpty) 'title': _title.text.trim(), 'major': _big,
                      }))),
        ],
        children: [
          LabelField('What is it about?', _title, hint: 'Better quotations'),
          const Text('How big is it?', style: AppText.row),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoicePill('Small changes', selected: !_big, onTap: () => setState(() => _big = false)),
            ChoicePill('A big new version', selected: _big, onTap: () => setState(() => _big = true)),
          ]),
          const SizedBox(height: 14),
          const Notice(Icons.info_outline_rounded,
              'Only testers see it until you give it to everyone.', tone: Tone.blue),
        ],
      );
}
