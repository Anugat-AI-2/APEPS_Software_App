import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// People who are not at one dealership, such as HR and Finance.
const centralTeam = 'Central team';
String placeOf(Json p) => textOf(p['unitName']).isEmpty ? centralTeam : '${p['unitName']}';
bool isWaiting(Json p) => p['role'] == 'pending';
bool usedThisWeek(Json p) =>
    p['lastSeenAt'] != null &&
    DateTime.now().difference(DateTime.parse('${p['lastSeenAt']}')).inDays < 7;

/// The same words for a job everywhere in the app.
String jobName(Json r) =>
    AppRole.values.any((x) => x != AppRole.staff && AppRole.fromCode('${r['code']}') == x)
        ? roleName('${r['code']}') : '${r['label']}';

/// Jobs that can be given to somebody.
List<Json> jobsToGive(Object? roles) => [
      for (final r in rowsOf(roles))
        if (r['code'] != 'pending' && r['isActive'] != false) r,
    ];
Future<Choice<String>?> pickJob(BuildContext context, Object? roles) =>
    pickOne(context, 'Which job role?', [
      for (final r in jobsToGive(roles))
        Choice('${r['code']}', jobName(r), textOf(r['description']), Icons.badge_outlined),
    ]);

/// "What did the server call this" in words.
String _didWhat(String action) => switch (action) {
      'user.created' => 'added',
      'user.deactivated' => 'stopped the login of',
      'user.reactivated' => 'started the login of',
      'user.role_changed' => 'changed the job role of',
      'user.role_change_requested' => 'asked for a new job role for',
      'user.role_change_approved' => 'approved a new job role for',
      'user.role_change_rejected' => 'refused a new job role for',
      'user.invite_resent' => 'sent the invite again to',
      'user.email_changed' => 'changed the email of',
      'unit.created' => 'added the dealership',
      'department.created' => 'added the department',
      _ => action.split('.').last.replaceAll('_', ' '),
    };

// ---- Staff and logins ----

class LoginsPage extends StatefulWidget {
  const LoginsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<LoginsPage> createState() => _LoginsPageState();
}

class _LoginsPageState extends State<LoginsPage> {
  static const _kinds = ['Everyone', 'Needs a job role', 'Not used this week', 'Stopped'];
  String _query = '', _kind = _kinds.first;

  bool _fits(Json p) => switch (_kinds.indexOf(_kind)) {
        1 => p['isActive'] == true && isWaiting(p),
        2 => p['isActive'] == true && !isWaiting(p) && !usedThisWeek(p),
        3 => p['isActive'] != true,
        _ => p['isActive'] == true,
      };

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Staff and logins',
        subtitle: 'Who can use the app, and what their job is',
        onHelp: widget.onHelp,
        footer: PrimaryButton('Add a person',
            icon: Icons.person_add_alt_1_rounded,
            onPressed: () => open(context, const EditPersonPage())),
        children: [
          SearchField(
              hint: 'Find a name, email or job', onChanged: (q) => setState(() => _query = q)),
          const SizedBox(height: 10),
          PillRow(_kinds, selected: _kind, onTap: (k) => setState(() => _kind = k)),
          const SizedBox(height: 10),
          Loaded(
              load: (s) => Future.wait([
                    s.get('/admin/users?includeInactive=true'),
                    s.get('/admin/users/seats'),
                    s.get('/admin/users/role-requests?status=pending'),
                  ]),
              builder: (context, all) {
                final people = rowsOf(all[0]), seats = all[1] as Json, asked = rowsOf(all[2]);
                final found = people
                    .where((p) =>
                        _fits(p) &&
                        '${p['name']} ${p['email']} ${roleName('${p['role']}')} ${p['employeeId']}'
                            .toLowerCase()
                            .contains(_query))
                    .toList();
                final waiting = people.where((p) => p['isActive'] == true && isWaiting(p)).toList();
                return Parts([
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: GoalRow('Logins taken in your plan', numOf(seats['used']),
                        numOf(seats['limit']),
                        color: numOf(seats['used']) >= numOf(seats['limit'])
                            ? AppColors.red
                            : AppColors.blue),
                  ),
                  const SizedBox(height: 10),
                  RowGroup(indent: 66, children: [
                    if (waiting.isNotEmpty)
                      LinkRow(Icons.work_outline_rounded, 'Give job roles',
                          '${peopleText(waiting.length)} cannot see anything yet',
                          tone: Tone.amber, onTap: () => open(context, const GiveJobsPage())),
                    if (asked.isNotEmpty)
                      LinkRow(Icons.how_to_vote_outlined, 'Job changes to decide',
                          '${asked.length} waiting for the CEO',
                          tone: Tone.amber, onTap: () => open(context, const JobChangesPage())),
                    LinkRow(Icons.upload_file_rounded, 'Add from Excel', 'Many people at once',
                        onTap: () => open(context, const PeopleListPage())),
                    LinkRow(Icons.account_tree_outlined, 'Who approves first',
                        'The manager who says yes before HR',
                        onTap: () => open(context, const BossesPage())),
                    LinkRow(Icons.history_rounded, 'What was changed', 'Who did what, newest first',
                        onTap: () => open(context, const ActivityPage())),
                  ]),
                  if (found.isEmpty)
                    const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Nothing('Nobody here', 'Try another word or list')),
                  for (final place in {for (final p in found) placeOf(p)}) ...[
                    GroupTitle(place, count: found.where((p) => placeOf(p) == place).length),
                    RowGroup(indent: 66, children: [
                      for (final p in found)
                        if (placeOf(p) == place) personLink(context, p),
                    ]),
                  ],
                ]);
              }),
        ],
      );
}

Widget personLink(BuildContext context, Json p) => LinkRow(
    Icons.person_rounded,
    '${p['name']}',
    [
      roleName('${p['role']}'),
      p['isActive'] != true
          ? 'login stopped'
          : p['lastSeenAt'] == null ? 'never opened the app' : 'used ${momentText(p['lastSeenAt'])}',
    ].join(', '),
    leading: Monogram('${p['name']}', size: 40),
    onTap: () => open(context, PersonLoginPage('${p['id']}')));

/// Everything about one person's login.
class PersonLoginPage extends StatelessWidget {
  const PersonLoginPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Person',
      load: (s) => Future.wait([
            s.get('/admin/users?includeInactive=true'),
            s.get('/admin/users/$id/memberships'),
            s.get('/admin/users/role-requests?status=pending'),
          ]),
      builder: (context, all) {
        final p = rowsOf(all[0]).where((p) => p['id'] == id).firstOrNull;
        if (p == null) {
          return const JobPage(title: 'Person', actions: [], children: [
            Nothing('This person is not here any more', 'Go back to the list'),
          ]);
        }
        final jobs = rowsOf(all[1]), name = '${p['name']}', first = name.split(' ').first;
        final asked = rowsOf(all[2]).where((r) => r['targetUserId'] == id).firstOrNull;
        final on = p['isActive'] == true, me = SampleScope.of(context).personId == id;
        final phone = p['phone'] as String?;
        return JobPage(title: 'Person', actions: const [], children: [
          Row(children: [
            Monogram(name, size: 54),
            const SizedBox(width: 14),
            Expanded(
              child: Parts([
                Text(name, style: AppText.pageTitle),
                Text('${roleName('${p['role']}')}, ${placeOf(p)}', style: AppText.body),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          if (!on) const Notice(Icons.block_rounded, 'This login is stopped. They cannot sign in.', tone: Tone.red),
          if (on && isWaiting(p))
            const Notice(Icons.hourglass_empty_rounded,
                'They cannot see anything until you give a job role.', tone: Tone.amber),
          if (asked != null)
            Notice(Icons.how_to_vote_outlined,
                'A change to ${roleName('${asked['requestedRole']}')} waits for the CEO.',
                tone: Tone.blue),
          Row(children: [
            RoundAction(Icons.call_rounded, 'Call', onTap: () => callPerson(context, name, phone)),
            RoundAction(Icons.chat_rounded, 'WhatsApp',
                onTap: () => messagePerson(context, name, phone)),
          ]),
          const SizedBox(height: 10),
          FactCard([
            ('Employee ID', textOf(p['employeeId'])),
            ('Email', textOf(p['email'])),
            ('Phone', textOf(phone)),
            ('Department', textOf(p['departmentName'])),
            ('Reports to', textOf(p['managerName'])),
            ('Place', textOf(p['location'])),
            ('Last used', p['lastSeenAt'] == null ? 'Never' : momentText(p['lastSeenAt'])),
          ]),
          const SizedBox(height: 12),
          RowGroup(indent: 66, children: [
            LinkRow(Icons.edit_outlined, 'Change the details', 'Name, phone, place and manager',
                onTap: () => open(context, EditPersonPage(person: p))),
            if (!me && asked == null)
              LinkRow(Icons.work_outline_rounded, 'Change the job role',
                  'Decides what they see in the app', onTap: () => _job(context, p)),
            LinkRow(Icons.alternate_email_rounded, 'Change the email', 'They sign in with it',
                onTap: () => open(context, _EmailPage(p))),
            LinkRow(Icons.layers_outlined, 'Other jobs',
                jobs.length < 2
                    ? 'For someone who works at two places'
                    : [for (final j in jobs) if (j['isDefault'] != true) jobName({'code': j['role'], 'label': j['roleLabel']})].join(', '),
                onTap: () => open(context, OtherJobsPage(p))),
            if (on)
              LinkRow(Icons.forward_to_inbox_rounded, 'Send the invite again',
                  'If the first email was lost',
                  onTap: () => send(context, done: 'The invite is sent to ${p['email']}',
                      (s) => s.post('/admin/users/$id/resend-invite'))),
            if (!me)
              on
                  ? LinkRow(Icons.block_rounded, 'Stop this login', 'Their work stays, they cannot sign in',
                      tone: Tone.red, onTap: () async {
                      if (await sure(context, 'Stop $first\'s login?',
                              'They are signed out and cannot come back until you start it again. '
                              'Their visits, leads and tasks stay.', 'Stop the login') &&
                          context.mounted) {
                        await send(context, done: '$first cannot sign in now',
                            (s) => s.post('/admin/users/$id/deactivate'));
                      }
                    })
                  : LinkRow(Icons.play_circle_outline_rounded, 'Start this login again',
                      'They can sign in like before', tone: Tone.green,
                      onTap: () => send(context, done: '$first can sign in again',
                          (s) => s.post('/admin/users/$id/reactivate'))),
          ]),
        ]);
      });

  /// The CEO decides job changes. The administrator only gives the first job.
  Future<void> _job(BuildContext context, Json p) async {
    final roles = await ask(context, '/admin/roles');
    if (roles == null || !context.mounted) return;
    final job = await pickJob(context, roles);
    if (job == null || job.value == p['role'] || !context.mounted) return;
    final model = SampleScope.of(context), name = '${p['name']}'.split(' ').first;
    if (model.role == AppRole.admin && !isWaiting(p)) {
      await send(context, done: 'Asked. It starts when the CEO says yes.',
          (s) => s.post('/admin/users/role-requests',
              {'targetUserId': p['id'], 'requestedRole': job.value}));
    } else {
      await send(context, done: '$name is ${job.title} now',
          (s) => s.patch('/admin/users/${p['id']}', {'role': job.value}));
    }
  }
}

class _EmailPage extends StatefulWidget {
  const _EmailPage(this.person);
  final Json person;
  @override
  State<_EmailPage> createState() => _EmailPageState();
}

class _EmailPageState extends State<_EmailPage> {
  final _email = TextEditingController(), _code = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = '/admin/users/${widget.person['id']}/email', email = _email.text.trim();
    final good = RegExp(r'^\S+@\S+\.\S+$').hasMatch(email);
    void again() => setState(() {});
    return JobPage(
      title: 'Change the email',
      actions: [
        if (_sent)
          PrimaryButton('Use this email',
              onPressed: _code.text.length != 6
                  ? null
                  : () => send(context, close: true, done: 'The email is changed',
                      (s) => s.post('$at/confirm', {'code': _code.text})))
        else ...[
          PrimaryButton('Send a code to check it',
              onPressed: !good
                  ? null
                  : () async {
                      if (await send(context, (s) => s.post('$at/request', {'email': email})) &&
                          mounted) {
                        setState(() => _sent = true);
                      }
                    }),
          QuietButton('Change it without a code', () async {
            if (!good) return showNote(context, 'Write the new email first.');
            if (await sure(context, 'Change it now?',
                    'Only if you are certain. $email becomes the sign-in at once.', 'Change it') &&
                context.mounted) {
              await send(context, close: true, done: 'The email is changed',
                  (s) => s.post(at, {'email': email}));
            }
          }),
        ],
      ],
      children: [
        FactCard([('Email now', '${widget.person['email']}')]),
        const SizedBox(height: 14),
        LabelField('New work email', _email, email: true, onChanged: again),
        if (_sent)
          LabelField('The 6 digits from the email', _code, number: true,
              help: 'We sent them to $email.', onChanged: again),
      ],
    );
  }
}

/// Adds somebody, or changes the details of [person].
class EditPersonPage extends StatefulWidget {
  const EditPersonPage({super.key, this.person});
  final Json? person;
  @override
  State<EditPersonPage> createState() => _EditPersonPageState();
}

class _EditPersonPageState extends State<EditPersonPage> {
  Json get _old => widget.person ?? const {};
  bool get _new => widget.person == null;
  TextEditingController _box(String k) => TextEditingController(text: textOf(_old[k]));
  late final _name = _box('name'), _code = _box('employeeId'), _email = _box('email'),
      _phone = _box('phone'), _town = _box('location'), _title = _box('designation');
  String? _role;
  // An empty place is the central team.
  late String? _unit = _new ? null : textOf(_old['unitId']);
  late String? _department = _old['departmentId'] as String?;
  late String? _boss = _old['managerId'] as String?;
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_name, _code, _email, _phone, _town, _title]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _phoneOk => _phone.text.replaceAll(RegExp(r'\D'), '').length >= 7;
  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      (!_new && _phone.text.trim().isEmpty || _phoneOk) &&
      (!_new ||
          _code.text.trim().isNotEmpty &&
              _email.text.contains('@') &&
              _role != null &&
              _unit != null);

  Future<void> _save() async {
    if (!_ready) return setState(() => _tried = true);
    final name = _name.text.trim(), unit = _unit, town = _town.text.trim();
    if (_new) {
      Json? made;
      final ok = await send(context, (s) async {
        made = await s.post('/admin/users', {
          'employeeId': _code.text.trim(), 'name': name, 'email': _email.text.trim(),
          'role': _role, 'phone': _phone.text.trim(),
          if (unit!.isEmpty) 'common': true else 'unitId': unit,
          'departmentId': ?_department, 'managerId': ?_boss,
          if (town.isNotEmpty) 'location': town,
          if (_title.text.trim().isNotEmpty) 'designation': _title.text.trim(),
        }) as Json?;
      });
      if (!ok || !mounted) return;
      final pages = Navigator.of(context)..pop();
      showNote(pages.context, made?['invite'] == 'already_exists'
          ? '$name is added. They already had a sign-in.'
          : '$name is added. The invite is in their email.');
      return;
    }
    final moved = unit != textOf(_old['unitId']);
    final changes = <String, dynamic>{
      if (name != _old['name']) 'name': name,
      if (_phone.text.trim().isNotEmpty && _phone.text.trim() != _old['phone'])
        'phone': _phone.text.trim(),
      if (town != textOf(_old['location'])) 'location': town,
      if (moved) if (unit!.isEmpty) 'common': true else 'unitId': unit,
      if (_boss != _old['managerId']) 'managerId': _boss ?? const Cleared(),
      if (_department != _old['departmentId'] && (_department != null || !moved))
        'departmentId': _department ?? const Cleared(),
    };
    if (changes.isEmpty) return Navigator.of(context).pop();
    await send(context, close: true, done: 'Changes saved',
        (s) => s.patch('/admin/users/${_old['id']}', changes));
  }

  @override
  Widget build(BuildContext context) => Loaded(
      page: _new ? 'Add a person' : 'Change the details',
      load: (s) => Future.wait([
            s.get('/org'), s.get('/admin/roles'), s.get('/admin/users?includeInactive=false'),
          ]),
      builder: (context, all) {
        final org = all[0] as Json, units = rowsOf(org['units']);
        final departments = rowsOf(org['departments'])
            .where((d) => textOf(d['unitId']) == (_unit ?? '-')).toList();
        final people = rowsOf(all[2]);
        void again() => setState(() {});
        String? must(bool ok, String why) => _tried && !ok ? why : null;
        String? named(List<Json> rows, String? id, [String key = 'name']) =>
            rows.where((r) => (r['id'] ?? r['code']) == id).firstOrNull?[key] as String?;
        return JobPage(
          title: _new ? 'Add a person' : 'Change the details',
          actions: [
            PrimaryButton(_new ? 'Add and send the invite' : 'Save changes',
                icon: Icons.check_rounded, onPressed: _save),
          ],
          children: [
            LabelField('Full name', _name, onChanged: again,
                error: must(_name.text.trim().isNotEmpty, 'Write their name.')),
            if (_new) ...[
              LabelField('Employee ID', _code, capitals: true, onChanged: again,
                  error: must(_code.text.trim().isNotEmpty, 'Write their employee ID.')),
              LabelField('Work email', _email, email: true, onChanged: again,
                  help: 'The invite goes here. They sign in with it.',
                  error: must(_email.text.contains('@'), 'Write a full email.')),
            ],
            LabelField('Mobile number', _phone, number: true, onChanged: again,
                error: must(_phoneOk || !_new && _phone.text.trim().isEmpty,
                    'Write a number with 10 digits.')),
            if (_new)
              PickField('Job role', named(rowsOf(all[1]), _role, 'label'),
                  error: must(_role != null, 'Choose what their job is.'), onTap: () async {
                final r = await pickJob(context, all[1]);
                if (r != null) setState(() => _role = r.value);
              }),
            PickField('Where they work', _unit == '' ? centralTeam : named(units, _unit),
                error: must(_unit != null, 'Choose a place.'), onTap: () async {
              final u = await pickOne(context, 'Where do they work?', [
                for (final u in units)
                  Choice('${u['id']}', '${u['name']}', '', Icons.storefront_rounded),
                const Choice('', centralTeam, 'HR, Finance and others for every dealership',
                    Icons.apartment_rounded),
              ]);
              if (u != null) {
                setState(() {
                  if (u.value != _unit) _department = null;
                  _unit = u.value;
                });
              }
            }),
            if (departments.isNotEmpty)
              PickField('Department', named(departments, _department), hint: 'None', onTap: () async {
                final d = await pickOne<String?>(context, 'Which department?', [
                  for (final d in departments)
                    Choice('${d['id']}', '${d['name']}', '', Icons.groups_outlined),
                  const Choice(null, 'None', '', Icons.remove_rounded),
                ]);
                if (d != null) setState(() => _department = d.value);
              }),
            PickField('Manager', named(people, _boss), hint: 'Nobody', onTap: () async {
              final m = await _pickBoss(context, people, _old['id']);
              if (m != null) setState(() => _boss = m.value);
            }),
            LabelField('Town', _town),
            if (_new) LabelField('Title on their card', _title, hint: 'Optional'),
          ],
        );
      });
}

Future<Choice<String?>?> _pickBoss(BuildContext context, List<Json> people, Object? not) =>
    pickOne<String?>(context, 'Who is their manager?', [
      const Choice(null, 'Nobody', '', Icons.remove_rounded),
      for (final m in people)
        if (m['id'] != not && m['isActive'] != false && !isWaiting(m))
          Choice('${m['id']}', '${m['name']}', '${roleName('${m['role']}')}, ${placeOf(m)}'),
    ]);

/// Somebody can have a job at more than one place. One is the main one.
class OtherJobsPage extends StatelessWidget {
  const OtherJobsPage(this.person, {super.key});
  final Json person;
  String get _at => '/admin/users/${person['id']}/memberships';

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Jobs',
      load: (s) => s.get(_at),
      builder: (context, all) => JobPage(
            title: 'Jobs of ${person['name']}',
            actions: [
              PrimaryButton('Add a job', icon: Icons.add_rounded,
                  onPressed: () => _add(context, rowsOf(all))),
            ],
            children: [
              const Notice(Icons.info_outline_rounded,
                  'With two jobs, they choose the place they are working for under More.',
                  tone: Tone.blue),
              RowGroup(indent: 66, children: [
                for (final j in rowsOf(all))
                  LinkRow(Icons.work_outline_rounded, jobName({'code': j['role'], 'label': j['roleLabel']}),
                      [_where(j), if (j['isDefault'] == true) 'main job'].join(', '),
                      tone: j['isDefault'] == true ? Tone.green : Tone.blue,
                      onTap: rowsOf(all).length == 1 ? null : () => _change(context, j)),
              ]),
            ],
          ));

  String _where(Json j) => switch (j['scopeLevel']) {
        'group' => 'Whole company',
        'vertical' => j['businessLine'] == 'mining' ? 'All mining sites' : 'All dealerships',
        _ => textOf(j['unitName']),
      };

  Future<void> _change(BuildContext context, Json j) async {
    final what = await pickOne(context, '${jobName({'code': j['role'], 'label': j['roleLabel']})}, ${_where(j)}', [
      if (j['isDefault'] != true) ...const [
        Choice('main', 'Make it the main job', 'The app opens with it', Icons.star_outline_rounded),
        Choice('remove', 'Take this job away', 'Their work there stays', Icons.delete_outline_rounded),
      ],
      if (j['isDefault'] == true)
        const Choice('', 'This is the main job', 'Make another one main to change it',
            Icons.star_rounded),
    ]);
    if (what == null || what.value.isEmpty || !context.mounted) return;
    await send(context, done: what.value == 'main' ? 'Main job changed' : 'Job taken away',
        (s) => what.value == 'main'
            ? s.patch('$_at/${j['id']}', {'isDefault': true})
            : s.delete('$_at/${j['id']}'));
  }

  Future<void> _add(BuildContext context, List<Json> has) async {
    final org = await ask(context, '/org') as Json?;
    if (org == null || !context.mounted) return;
    final roles = await ask(context, '/admin/roles');
    if (roles == null || !context.mounted) return;
    final place = await pickOne(context, 'At which place?', [
      for (final u in rowsOf(org['units']))
        if (!has.any((j) => j['unitId'] == u['id']))
          Choice('${u['id']}', '${u['name']}', '', Icons.storefront_rounded),
      if (!has.any((j) => j['scopeLevel'] != 'unit'))
        const Choice('', 'All dealerships', centralTeam, Icons.apartment_rounded),
    ]);
    if (place == null || !context.mounted) return;
    final job = await pickJob(context, roles);
    if (job == null || !context.mounted) return;
    await send(context, done: '${job.title} at ${place.title} added', (s) => s.post(_at, {
          'scopeLevel': place.value.isEmpty ? 'vertical' : 'unit',
          if (place.value.isEmpty) 'businessLine': 'dealership' else 'unitId': place.value,
          'role': job.value,
        }));
  }
}

/// First job roles for people who came from an Excel list.
class GiveJobsPage extends StatefulWidget {
  const GiveJobsPage({super.key});
  @override
  State<GiveJobsPage> createState() => _GiveJobsPageState();
}

class _GiveJobsPageState extends State<GiveJobsPage> {
  final _given = <String, String>{};

  Future<void> _save() async {
    var wrong = <String>[];
    final ok = await send(context, (s) async {
      final said = await s.post('/admin/users/assign-roles', {
        'assignments': [
          for (final e in _given.entries) {'userId': e.key, 'role': e.value},
        ],
      });
      wrong = [for (final r in rowsOf(said is List ? said : null)) if (r['ok'] != true) '${r['error']}'];
    });
    if (!ok || !mounted) return;
    showNote(context, wrong.isEmpty
        ? '${peopleText(_given.length)} can work now'
        : 'Not all were saved. ${wrong.first}');
    setState(_given.clear);
  }

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Give job roles',
      load: (s) => Future.wait([s.get('/admin/users?includeInactive=false'), s.get('/admin/roles')]),
      builder: (context, all) {
        final people = rowsOf(all[0]).where((p) => isWaiting(p) && p['isActive'] == true).toList();
        final roles = jobsToGive(all[1]);
        return JobPage(
          title: 'Give job roles',
          actions: [
            if (people.isNotEmpty)
              PrimaryButton(_given.isEmpty ? 'Choose a job first' : 'Save for ${peopleText(_given.length)}',
                  onPressed: _given.isEmpty ? null : _save),
          ],
          children: [
            if (people.isEmpty)
              const Nothing('Everyone has a job role', 'New people from Excel show up here',
                  icon: Icons.check_rounded),
            for (final p in people)
              PickField(
                  '${p['name']}, ${placeOf(p)}',
                  roles.where((r) => r['code'] == _given['${p['id']}']).map(jobName).firstOrNull,
                  hint: textOf(p['designation']).isEmpty
                      ? 'Choose the job role' : 'Excel says: ${p['designation']}',
                  onTap: () async {
                    final r = await pickJob(context, all[1]);
                    if (r != null) setState(() => _given['${p['id']}'] = r.value);
                  }),
          ],
        );
      });
}

/// Changes of job role that were asked for.
class JobChangesPage extends StatelessWidget {
  const JobChangesPage({super.key});
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Job changes',
      load: (s) async => rowsOf(await s.get('/admin/users/role-requests')),
      builder: (context, all) {
        final ceo = SampleScope.of(context).role == AppRole.ceo;
        final wait = all.where((r) => r['status'] == 'pending').toList();
        final done = all.where((r) => r['status'] != 'pending').toList();
        return JobPage(title: 'Job changes', actions: const [], children: [
          if (!ceo)
            const Notice(Icons.info_outline_rounded,
                'Only the CEO can say yes. You don\'t need to do anything.', tone: Tone.blue),
          if (wait.isEmpty) const Nothing('Nothing is waiting', 'New ones will show up here'),
          for (final r in wait) ...[
            RowGroup(children: [
              CompactRow(
                  leading: Monogram('${r['targetUserName']}', size: 40),
                  title: '${r['targetUserName']}',
                  text: '${roleName('${r['currentRole']}')} to ${roleName('${r['requestedRole']}')}\n'
                      'Asked by ${r['requestedByName']}, ${momentText(r['createdAt'])}'),
              if (ceo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: Row(children: [
                    Expanded(child: OutlinedButton(
                        onPressed: () => _decide(context, r, false), child: const Text('No'))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(
                        onPressed: () => _decide(context, r, true), child: const Text('Approve'))),
                  ]),
                ),
            ]),
            const SizedBox(height: 10),
          ],
          if (done.isNotEmpty) ...[
            const GroupTitle('Decided'),
            RowGroup(indent: 66, children: [
              for (final r in done)
                CompactRow(
                    leading: IconTile(
                        r['status'] == 'approved' ? Icons.check_rounded : Icons.close_rounded,
                        tone: r['status'] == 'approved' ? Tone.green : Tone.red, size: 40),
                    title: '${r['targetUserName']}',
                    text: '${roleName('${r['requestedRole']}')}, ${r['status'] == 'approved' ? 'yes' : 'no'} '
                        'by ${textOf(r['decidedByName'])}'),
            ]),
          ],
        ]);
      });

  void _decide(BuildContext context, Json r, bool yes) =>
      send(context, done: yes ? 'Approved. The new job starts now.' : 'Refused',
          (s) => s.post('/admin/users/role-requests/${r['id']}/decision', {'approve': yes}));
}

/// Leave and visits go to this person before HR.
class BossesPage extends StatelessWidget {
  const BossesPage({super.key});
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Who approves first',
      load: (s) async => rowsOf(await s.get('/admin/users?includeInactive=false')),
      builder: (context, all) {
        final hr = [for (final p in all) if (p['role'] == 'hr_manager') '${p['name']}'];
        final rest = all
            .where((p) => !const ['ceo', 'admin', 'administrator'].contains(p['role']))
            .toList()
          ..sort((a, b) => (a['managerId'] == null ? 0 : 1) - (b['managerId'] == null ? 0 : 1));
        return JobPage(title: 'Who approves first', actions: const [], children: [
          Notice(Icons.info_outline_rounded,
              'Leave goes to the manager first, then to HR'
              '${hr.isEmpty ? '. Nobody has the HR job yet.' : ' (${hr.join(', ')}).'}',
              tone: hr.isEmpty ? Tone.amber : Tone.blue),
          RowGroup(indent: 66, children: [
            for (final p in rest)
              LinkRow(Icons.person_rounded, '${p['name']}',
                  p['managerId'] == null ? 'No manager yet' : 'Manager: ${p['managerName']}',
                  leading: Monogram('${p['name']}', size: 40), onTap: () async {
                final m = await _pickBoss(context, all, p['id']);
                if (m == null || m.value == p['managerId'] || !context.mounted) return;
                await send(context, done: 'Manager saved',
                    (s) => s.patch('/admin/users/${p['id']}', {'managerId': m.value ?? const Cleared()}));
              }),
          ]),
        ]);
      });
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'What was changed',
      load: (s) async => rowsOf(await s.get('/admin/users/activity?limit=50')),
      builder: (context, all) => JobPage(title: 'What was changed', actions: const [], children: [
            if (all.isEmpty)
              const Nothing('Nothing yet', 'New people and changes show up here')
            else
              RowGroup(indent: 66, children: [
                for (final a in all)
                  CompactRow(
                      leading: Monogram('${a['actorName']}', size: 40),
                      title: '${a['actorName']} ${_didWhat('${a['action']}')} ${textOf(a['targetName'])}'.trim(),
                      text: momentText(a['at'])),
              ]),
          ]));
}

/// Many people from an Excel file: checked first, then added.
class PeopleListPage extends StatefulWidget {
  const PeopleListPage({super.key});
  @override
  State<PeopleListPage> createState() => _PeopleListPageState();
}

class _PeopleListPageState extends State<PeopleListPage> {
  Json? _list;
  Timer? _look;

  @override
  void dispose() {
    _look?.cancel();
    super.dispose();
  }

  Future<void> _choose() async {
    final model = SampleScope.of(context), file = await model.chooseList();
    if (file == null || !mounted) return;
    if (file.bytes.length > 2 * 1024 * 1024) {
      return showNote(context, 'This file is larger than 2 MB. Split it in two.');
    }
    await send(context, (s) async {
      final said = await s.post('/admin/users/imports',
          {'fileName': file.name, 'fileContent': base64Encode(file.bytes)}) as Json;
      if (mounted) setState(() => _list = said);
    });
  }

  Future<void> _add() async {
    if (!await send(context, (s) => s.post('/admin/users/imports/${_list!['id']}/commit'))) return;
    await _again();
  }

  /// Adding many people takes the server a while.
  Future<void> _again() async {
    if (!mounted) return;
    final now = await ask(context, '/admin/users/imports/${_list!['id']}') as Json?;
    if (now == null || !mounted) return;
    setState(() => _list = now);
    if (now['status'] == 'processing') _look = Timer(const Duration(seconds: 2), _again);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    if (list == null) {
      return JobPage(title: 'Add from Excel', actions: [
        PrimaryButton('Choose the file', icon: Icons.upload_file_rounded, onPressed: _choose),
        QuietButton('Get the blank sheet', () => keepSheet(context, 'people.xlsx',
            (s) => s.file('/admin/users/imports/template'))),
      ], children: const [
        Notice(Icons.info_outline_rounded,
            'One person on each line. The first line needs these names: Employee ID, Name, Email, '
            'Phone, Dealership. Write Common for HR and Finance. You can add Designation and Location.',
            tone: Tone.blue),
        Notice(Icons.fact_check_outlined,
            'You see every line before anybody is added. Then each person gets an invite, and you '
            'give the job roles.',
            tone: Tone.grey),
      ]);
    }
    final rows = rowsOf(list['rows']), n = list['counts'] as Json;
    final review = list['status'] == 'review', ready = numOf(n['ready']);
    final bad = rows.where((r) => r['status'] == 'invalid' || r['status'] == 'failed').toList();
    final made = numOf(n['created']);
    return JobPage(
      title: '${list['fileName']}',
      actions: [
        if (review)
          PrimaryButton(ready == 0 ? 'Nobody can be added yet' : 'Add ${peopleText(ready)}',
              onPressed: ready == 0 ? null : _add),
        if (review || list['status'] == 'completed') QuietButton('Choose another file', _choose),
        if (list['status'] == 'completed' && made > 0)
          PrimaryButton('Give job roles', onPressed: () => open(context, const GiveJobsPage())),
      ],
      children: [
        if (list['status'] == 'processing')
          const Notice(Icons.hourglass_top_rounded, 'Adding people. This takes a moment.', tone: Tone.blue),
        if (list['status'] == 'completed')
          Notice(made == 0 ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              made == 0 ? 'Nobody was added. See below why.'
                  : '${peopleText(made)} added. The invites are sent.',
              tone: made == 0 ? Tone.red : Tone.green),
        FactCard([
          ('Lines', '${n['total']}'),
          if (review) ('Ready', '$ready'),
          ('To fix', '${bad.length}'),
          ('Already here', '${n['exists'] ?? 0}'),
        ]),
        if (bad.isNotEmpty) ...[
          const GroupTitle('Fix these in Excel'),
          RowGroup(indent: 66, children: [
            for (final r in bad)
              CompactRow(
                  leading: const IconTile(Icons.error_outline_rounded, tone: Tone.red, size: 40),
                  title: 'Line ${r['rowNumber']}: ${textOf(r['name']).isEmpty ? 'no name' : r['name']}',
                  text: ((r['errors'] as List?) ?? const []).join('. ')),
          ]),
        ],
        if (bad.length < rows.length) const GroupTitle('In the file'),
        if (bad.length < rows.length) RowGroup(indent: 66, children: [
          for (final r in rows.where((r) => !bad.contains(r)))
            CompactRow(
                leading: Monogram(textOf(r['name']).isEmpty ? '?' : '${r['name']}', size: 40),
                title: '${r['name']}',
                text: [
                  switch (r['status']) {
                    'ready' => 'Ready', 'created' => 'Added', 'exists' => 'Already in the app',
                    _ => 'Waiting',
                  },
                  textOf(r['designation']), textOf(r['branch']),
                ].where((t) => t.isNotEmpty).join(', ')),
        ]),
      ],
    );
  }
}

// ---- Dealerships ----

class PlacesPage extends StatelessWidget {
  const PlacesPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Dealerships',
        subtitle: 'Each place, its departments and people',
        onHelp: onHelp,
        footer: PrimaryButton('Add a dealership',
            icon: Icons.add_business_rounded, onPressed: () => open(context, const _AddPlace())),
        children: [
          Loaded(
              load: (s) async => await s.get('/org') as Json,
              builder: (context, org) {
                final people = rowsOf(org['people']), departments = rowsOf(org['departments']);
                String about(String id) {
                  final names = [
                    for (final d in departments) if (textOf(d['unitId']) == id) '${d['name']}',
                  ];
                  final n = people.where((p) => textOf(p['unitId']) == id).length;
                  return '${peopleText(n)}, ${names.isEmpty ? 'no departments yet' : names.join(', ')}';
                }

                return RowGroup(indent: 66, children: [
                  for (final u in rowsOf(org['units']))
                    LinkRow(Icons.storefront_rounded, '${u['name']}', about('${u['id']}'),
                        leading: Monogram('${u['name']}', size: 40),
                        onTap: () => open(context, PlacePage('${u['id']}', '${u['name']}'))),
                  LinkRow(Icons.apartment_rounded, centralTeam, about(''),
                      onTap: () => open(context, const PlacePage('', centralTeam))),
                ]);
              }),
        ],
      );
}

/// One dealership, or the central team when [id] is empty.
class PlacePage extends StatelessWidget {
  const PlacePage(this.id, this.name, {super.key});
  final String id, name;
  @override
  Widget build(BuildContext context) => Loaded(
      page: name,
      load: (s) async => await s.get('/org') as Json,
      builder: (context, org) {
        final people = rowsOf(org['people']).where((p) => textOf(p['unitId']) == id).toList();
        final departments =
            rowsOf(org['departments']).where((d) => textOf(d['unitId']) == id).toList();
        return JobPage(title: name, actions: const [], children: [
          GroupTitle('Departments', action: 'Add one', onAction: () => _add(context)),
          if (departments.isEmpty)
            Nothing('No departments yet',
                id.isEmpty ? 'Add HR, Finance or Accounts' : 'Add Sales, Service or Parts',
                icon: Icons.groups_outlined)
          else
            RowGroup(indent: 66, children: [
              for (final d in departments)
                LinkRow(Icons.groups_outlined, '${d['name']}',
                    peopleText(people.where((p) => p['departmentId'] == d['id']).length),
                    onTap: () => open(context, _DepartmentPage('${d['name']}', name,
                        people.where((p) => p['departmentId'] == d['id']).toList()))),
            ]),
          GroupTitle('People', count: people.length),
          if (people.isEmpty)
            const Nothing('Nobody here yet', 'Add people in Staff and logins')
          else
            RowGroup(indent: 66, children: [for (final p in people) personRow(context, p)]),
        ]);
      });

  Future<void> _add(BuildContext context) async {
    final name = await askWords(context, 'New department', 'Name', 'Add department');
    if (name == null || !context.mounted) return;
    await send(context, done: '$name added',
        (s) => id.isEmpty
            ? s.post('/org/departments', {'name': name, 'businessLine': 'dealership'})
            : s.post('/org/units/$id/departments', {'name': name}));
  }
}

Widget personRow(BuildContext context, Json p) => LinkRow(Icons.person_rounded, '${p['name']}',
    roleName('${p['role']}'),
    leading: Monogram('${p['name']}', size: 40),
    onTap: SampleScope.of(context).may('users.manage')
        ? () => open(context, PersonLoginPage('${p['id']}'))
        : null);

class _DepartmentPage extends StatelessWidget {
  const _DepartmentPage(this.name, this.place, this.people);
  final String name, place;
  final List<Json> people;
  @override
  Widget build(BuildContext context) => JobPage(title: name, actions: const [], children: [
        Text('$place, ${peopleText(people.length)}', style: AppText.body),
        const SizedBox(height: 10),
        if (people.isEmpty)
          const Nothing('Nobody here yet', 'Open a person and choose this department')
        else
          RowGroup(indent: 66, children: [for (final p in people) personRow(context, p)]),
      ]);
}

/// One line to write, in a sheet. Null when it was closed or left empty.
Future<String?> askWords(BuildContext context, String title, String label, String button,
    {String was = '', String? help, int lines = 1}) {
  final box = TextEditingController(text: was);
  return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(sheet).bottom),
            child: Parts([
              Text(title, style: AppText.pageTitle),
              const SizedBox(height: 12),
              LabelField(label, box, help: help, lines: lines),
              PrimaryButton(button, onPressed: () {
                final text = box.text.trim();
                text.isEmpty ? showNote(sheet, 'Write something first.') : Navigator.of(sheet).pop(text);
              }),
            ]),
          ));
}

class _AddPlace extends StatefulWidget {
  const _AddPlace();
  @override
  State<_AddPlace> createState() => _AddPlaceState();
}

class _AddPlaceState extends State<_AddPlace> {
  final _name = TextEditingController();
  final _departments = {'Sales', 'Service', 'Parts'}, _all = ['Sales', 'Service', 'Parts', 'Workshop'];
  bool _mine = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    return JobPage(
      title: 'Add a dealership',
      actions: [
        PrimaryButton(name.isEmpty ? 'Write its name' : 'Create $name',
            onPressed: name.isEmpty
                ? null
                : () => send(context, close: true, done: '$name is ready. Now add its people.',
                    (s) => s.post('/org/units', {
                          'name': name, 'businessLine': _mine ? 'mining' : 'dealership',
                          'divisions': [for (final d in _all) if (_departments.contains(d)) d],
                        }))),
      ],
      children: [
        LabelField('Name', _name, hint: 'Epiroc Ranchi', onChanged: () => setState(() {})),
        const Text('What is it?', style: AppText.row),
        const SizedBox(height: 8),
        PillRow(const ['Dealership', 'Mining site'],
            selected: _mine ? 'Mining site' : 'Dealership',
            onTap: (t) => setState(() => _mine = t == 'Mining site')),
        const SizedBox(height: 16),
        const Text('Its departments', style: AppText.row),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in _all)
            ChoicePill(d, selected: _departments.contains(d), onTap: () => setState(() =>
                _departments.contains(d) ? _departments.remove(d) : _departments.add(d))),
        ]),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: () async {
                final d = await askWords(context, 'Another department', 'Name', 'Add');
                if (d != null && mounted) {
                  setState(() {
                    if (!_all.contains(d)) _all.add(d);
                    _departments.add(d);
                  });
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Another one')),
        ),
      ],
    );
  }
}
