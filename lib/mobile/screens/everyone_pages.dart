import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../blobs.dart';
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
import 'task_pages.dart';

// ---- Notifications ----

/// Opens what a notification is about: its own page, or the list it is in.
void openAbout(BuildContext context, String event, Object? kind, Object? id) {
  final model = SampleScope.of(context), pages = [...model.role.bar, ...model.role.moreOwn];
  if (kind == 'task') {
    open(context, TaskPage('$id'));
    return;
  }
  final wish = event.startsWith('calendar')
      ? [AppPage.calendar]
      : switch (kind) {
          'leave' => ['applied', 'requested', 'gm_approved'].any(event.endsWith)
              ? [AppPage.approvals, AppPage.leave] : [AppPage.leave, AppPage.approvals],
          'visit' => [AppPage.approvals, AppPage.sales],
          'lead' => [AppPage.sales, AppPage.leads, AppPage.payments],
          _ => const <AppPage>[],
        };
  // The person's own work comes before the page for deciding.
  if (model.role.visits && kind == 'visit') return openPage(context, AppPage.sales);
  final place = wish.where(pages.contains).firstOrNull;
  if (place != null) openPage(context, place);
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  String _show = 'All';
  static final _kinds = <String, bool Function(Json)>{
    'All': (_) => true,
    'Unread': (n) => n['read'] != true,
    for (final (name, kind) in const [('Sales', 'sales'), ('Tasks', 'task'), ('Visits', 'visit'),
      ('Leave', 'leave')])
      name: (n) => n['category'] == kind,
  };

  static (IconData, Tone) _look(String event) => event.contains('reject') ||
          event.contains('sent_back') || event.contains('overdue')
      ? (Icons.error_outline_rounded, Tone.red)
      : switch (event.split('.').first) {
          'task' => (Icons.task_alt_rounded, Tone.blue),
          'leave' || 'attendance' || 'hr' => (Icons.beach_access_outlined, Tone.green),
          'visit' => (Icons.place_outlined, Tone.green),
          'calendar' || 'meeting' => (Icons.groups_outlined, Tone.amber),
          'lead' || 'sales' || 'quotation' => (Icons.handshake_outlined, Tone.blue),
          'payment' || 'finance' => (Icons.payments_outlined, Tone.green),
          _ => (Icons.notifications_none_rounded, Tone.grey),
        };

  void _open(BuildContext context, Json n) {
    final to = n['subject'] as Map?;
    if (n['read'] != true) {
      // Reading it matters less than getting there.
      SampleScope.of(context).send((s) => s.post('/notifications/${n['id']}/read'));
    }
    openAbout(context, '${n['eventType']}', to?['kind'], to?['id']);
  }

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Notifications',
        subtitle: 'Tap one to go there. Swipe to remove',
        onHelp: widget.onHelp,
        children: [
          Loaded(
              load: (s) async => rowsOf(await s.get('/notifications')),
              builder: (context, all) {
                if (all.isEmpty) {
                  return const Nothing('Nothing new', 'We tell you here when something happens',
                      icon: Icons.notifications_none_rounded);
                }
                final some = all.where(_kinds[_show]!).toList();
                final fresh = some.where((n) => n['read'] != true).toList();
                final old = some.where((n) => n['read'] == true).toList();
                return Parts([
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(spacing: 8, children: [
                      for (final k in _kinds.entries)
                        if (all.where(k.value).length case final n when n > 0 || k.key == _show)
                          ChoicePill('${k.key}  $n', selected: k.key == _show,
                              onTap: () => setState(() => _show = k.key)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  if (some.isEmpty)
                    Nothing('Nothing here', _show == 'Unread' ? 'You have read everything' : 'Choose "All" to see the rest',
                        icon: Icons.notifications_none_rounded),
                  if (fresh.isNotEmpty) ...[
                    GroupTitle('New', count: fresh.length, action: 'Mark all as read',
                        onAction: () => send(context, (s) => s.post('/notifications/read-all'))),
                    _list(context, fresh),
                  ],
                  if (old.isNotEmpty) ...[const GroupTitle('Read before'), _list(context, old)],
                ]);
              }),
        ],
      );

  Widget _list(BuildContext context, List<Json> rows) => RowGroup(indent: 66, children: [
        for (final n in rows)
          Dismissible(
            key: ValueKey(n['id']),
            background: const ColoredBox(color: AppColors.redSoft),
            onDismissed: (_) => send(context, (s) => s.delete('/notifications/${n['id']}')),
            child: () {
              final (icon, tone) = _look('${n['eventType']}');
              return LinkRow(icon, '${n['title']}',
                  '${momentText(n['occurredAt'])}\n${textOf(n['message'])}'.trim(),
                  tone: tone, onTap: () => _open(context, n));
            }(),
          ),
      ]);
}

// ---- Ask APEPS ----

class _Said {
  _Said(this.mine, this.text, {this.source = '', this.actions = const []});
  final bool mine;
  final String text, source;
  final List<Json> actions;
}

/// A chat about your own work, by typing or speaking.
class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final _text = TextEditingController(), _scroll = ScrollController();
  final _said = <_Said>[];
  final _settled = <String, String>{};
  bool _thinking = false, _hearing = false, _aloud = false;

  /// The answer being read aloud now.
  _Said? _reading;
  SampleModel? _model;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _model = SampleScope.of(context);
  }

  Future<void> _read(_Said s) async {
    if (_reading == s) return _quiet();
    setState(() => _reading = s);
    final ok = await _model!.readAloud(s.text.replaceAll(RegExp(r'[*#`_]'), ''));
    if (!mounted || _reading != s) return;
    setState(() => _reading = null);
    if (!ok) showNote(context, 'This phone has no voice to read with. Add one in its settings.');
  }

  void _quiet() {
    if (_reading == null) return;
    setState(() => _reading = null);
    _model!.stopReading();
  }

  @override
  void dispose() {
    if (_reading != null) _model?.stopReading();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static List<String> _ideas(AppRole r) => [
        'What should I do first today?',
        if (r.visits) 'Which visits do I have this week?',
        if (r.isFinance) 'Which payments are overdue?',
        if (r == AppRole.gmSales || r == AppRole.ceo) 'How is the team doing this month?',
        if (r == AppRole.hr) 'Who is on leave today?',
        'Which tasks are late?',
        if (r.isMarked) 'How much leave do I have left?',
      ];

  void _down() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> _ask(String question) async {
    if (question.trim().isEmpty || _thinking) return;
    final store = SampleScope.of(context).store;
    final before = [
      for (final s in _said.skip(_said.length > 12 ? _said.length - 12 : 0))
        {'who': s.mine ? 'me' : 'ai', 'text': s.text},
    ];
    _text.clear();
    _quiet();
    setState(() {
      _said.add(_Said(true, question.trim()));
      _thinking = true;
    });
    _down();
    _Said answer;
    var good = false;
    try {
      final a = await store.post('/assistant/chat', {
        'message': question.trim(), 'history': before, 'context': {'path': '/'},
      });
      answer = _Said(false, '${a['reply']}', source: textOf(a['source']),
          actions: rowsOf(a['actions']));
      good = a['blocked'] != true;
    } on ApiProblem catch (e) {
      answer = _Said(false, e.text);
    }
    if (!mounted) return;
    setState(() {
      _said.add(answer);
      _thinking = false;
    });
    _down();
    if (_aloud && good) _read(answer);
  }

  Future<void> _speak() async {
    _quiet();
    setState(() => _hearing = true);
    final heard = await SampleScope.of(context).listen((t) => _text.text = t);
    if (!mounted) return;
    setState(() => _hearing = false);
    // The person reads it once before it is sent.
    if (heard == null) {
      showNote(context, 'I heard nothing. Allow the microphone, or type it.');
    } else {
      _text.text = heard;
    }
  }

  Future<void> _settle(Json action, bool yes) async {
    final id = '${action['id']}';
    final ok = await send(context, done: yes ? 'Done' : 'Not done, as you wish',
        (s) => s.post('/assistant/actions/$id/${yes ? 'confirm' : 'dismiss'}'));
    if (ok && mounted) setState(() => _settled[id] = yes ? 'Done' : 'You said no');
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return Scaffold(
      appBar: AppBar(
          backgroundColor: AppColors.canvas,
          surfaceTintColor: Colors.transparent,
          title: const Text('Ask APEPS', style: AppText.section),
          actions: [
            IconButton(
                tooltip: _aloud ? 'Stop reading answers aloud' : 'Read answers aloud',
                icon: Icon(_aloud ? Icons.volume_up_rounded : Icons.volume_off_outlined),
                onPressed: () {
                  setState(() => _aloud = !_aloud);
                  if (!_aloud) _quiet();
                  showNote(context, _aloud
                      ? 'New answers are read aloud' : 'Answers are not read aloud');
                }),
            if (_said.isNotEmpty)
              IconButton(tooltip: 'Start again', icon: const Icon(Icons.edit_square),
                  onPressed: _thinking ? null : () {
                    _quiet();
                    setState(() {
                      _said.clear();
                      _settled.clear();
                    });
                  }),
            TextButton(onPressed: () => open(context, const AskPersonPage()),
                child: const Text('Ask a person')),
          ]),
      body: PageBackground(
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (_said.isEmpty) ...[
                      const HeroCard('', 'What do you want to know?',
                          leading: CircleAvatar(
                              radius: 26,
                              backgroundColor: Colors.white,
                              child: AnugatStar(size: 30, color: AppColors.ink)),
                          note: 'Ask in your own words. Answers are about your own work.'),
                      const SizedBox(height: 10),
                      RowGroup(indent: 66, children: [
                        for (final i in _ideas(model.role))
                          LinkRow(Icons.auto_awesome_rounded, i, 'Tap to ask', tone: Tone.amber,
                              onTap: () => _ask(i)),
                      ]),
                    ],
                    for (final s in _said) _Bubble(s, settled: _settled, onSettle: _settle,
                        reading: _reading == s, onRead: () => _read(s)),
                    if (_thinking)
                      const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Looking it up...', style: AppText.meta)),
                  ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      style: AppText.body.copyWith(color: AppColors.ink),
                      decoration: InputDecoration(
                          hintText: _hearing ? 'Speak now...' : 'Type your question')),
                ),
                IconButton(
                    tooltip: 'Speak',
                    onPressed: _hearing ? null : _speak,
                    icon: Icon(_hearing ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
                        color: AppColors.black)),
                IconButton.filled(
                    tooltip: 'Send',
                    style: IconButton.styleFrom(backgroundColor: AppColors.black),
                    onPressed: _thinking ? null : () => _ask(_text.text),
                    icon: const Icon(Icons.arrow_upward_rounded)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.said, {required this.settled, required this.onSettle,
      required this.reading, required this.onRead});
  final _Said said;
  final bool reading;
  final VoidCallback onRead;
  final Map<String, String> settled;
  final void Function(Json action, bool yes) onSettle;
  @override
  Widget build(BuildContext context) => Align(
        alignment: said.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: EdgeInsets.only(bottom: 10, left: said.mine ? 48 : 0, right: said.mine ? 0 : 28),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
              color: said.mine ? AppColors.black : Colors.white,
              borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(said.text.replaceAll('**', ''),
                style: AppText.body.copyWith(color: said.mine ? Colors.white : AppColors.ink)),
            if (!said.mine)
              Wrap(children: [TextButton.icon(
                  onPressed: onRead,
                  icon: Icon(reading ? Icons.stop_rounded : Icons.volume_up_outlined, size: 18),
                  label: Text(reading ? 'Stop' : 'Read aloud')),
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: said.text.replaceAll('**', '')));
                    showNote(context, 'Copied');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy'))]),
            for (final a in said.actions) ...[
              const Divider(height: 22),
              Text('${a['summary']}', style: AppText.row),
              for (final f in rowsOf(a['fields']))
                Text('${f['label']}: ${f['value']}', style: AppText.meta),
              const SizedBox(height: 8),
              if (settled['${a['id']}'] case final done?)
                StatusPill(done, icon: done == 'Done' ? Icons.check_rounded : Icons.close_rounded,
                    tone: done == 'Done' ? Tone.green : Tone.grey)
              else
                Wrap(spacing: 8, runSpacing: 8, children: [
                  SmallButton('Yes, do it', onPressed: () => onSettle(a, true)),
                  SmallButton('No', soft: true, onPressed: () => onSettle(a, false)),
                ]),
            ],
          ]),
        ),
      );
}

/// Writes to the administrator, and shows what they answered.
class AskPersonPage extends StatefulWidget {
  const AskPersonPage({super.key});
  @override
  State<AskPersonPage> createState() => _AskPersonPageState();
}

class _AskPersonPageState extends State<AskPersonPage> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _text.text.trim().length > 4;
    return JobPage(title: 'Ask a person', actions: [
      PrimaryButton(ready ? 'Send' : 'Write your question', icon: Icons.send_rounded,
          onPressed: !ready
              ? null
              : () async {
                  final sent = await send(context,
                      done: 'Sent. Your administrator will answer here.',
                      (s) => s.post('/assistant/help', {'message': _text.text.trim()}));
                  if (sent && mounted) setState(_text.clear);
                }),
    ], children: [
      LabelField('What is the problem?', _text, lines: 4, onChanged: () => setState(() {}),
          help: 'Your administrator reads it. Do not write a password here.'),
      const GroupTitle('What you asked before'),
      Loaded(
          load: (s) async => rowsOf(await s.get('/assistant/help/mine')),
          builder: (context, all) => all.isEmpty
              ? const Nothing('Nothing yet', 'Questions and answers show up here')
              : RowGroup(indent: 66, children: [
                  for (final q in all)
                    CompactRow(
                        leading: IconTile(
                            q['adminNote'] == null
                                ? Icons.schedule_rounded : Icons.mark_chat_read_outlined,
                            tone: q['adminNote'] == null ? Tone.amber : Tone.green, size: 40),
                        title: '${q['message']}',
                        text: q['adminNote'] == null
                            ? '${plainDate(q['createdAt'])}, waiting for an answer'
                            : 'Answer: ${q['adminNote']}'),
                ])),
    ]);
  }
}

// ---- Videos ----

class VideosPage extends StatelessWidget {
  const VideosPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'How-to videos',
        subtitle: 'Watch how a job is done',
        onHelp: onHelp,
        children: [
          const HeroCard('', 'See it done once', tone: 1,
              icon: Icons.play_arrow_rounded,
              note: 'Videos use mobile data. Wi-Fi is better.'),
          const SizedBox(height: 10),
          Loaded(
              load: (s) async => rowsOf(await s.get('/resources/videos')),
              builder: (context, all) => all.isEmpty
                  ? const Nothing('No videos yet', 'New ones show up here',
                      icon: Icons.play_circle_outline_rounded)
                  : RowGroup(indent: 66, children: [
                      for (final v in all)
                        LinkRow(Icons.play_arrow_rounded, '${v['title']}',
                            textOf(v['description']), tone: Tone.amber,
                            onTap: () => openLink(context, textOf(v['url']))),
                    ])),
        ],
      );
}

// ---- Who reports to whom ----

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

String _job(Json p) => [
      roleName('${p['role']}'),
      if (p['unitName'] != null) '${p['unitName']}' else if (p['location'] != null) '${p['location']}',
    ].join(', ');

Widget _person(BuildContext context, Json p, List<Json> all) => LinkRow(
    Icons.person_rounded, '${p['name']}', _job(p),
    leading: Monogram('${p['name']}', size: 40),
    onTap: () => open(context, _PersonPage(p, all)));

class _PeoplePageState extends State<PeoplePage> {
  String _query = '';
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'My Hiralal',
        subtitle: 'Who reports to whom',
        onHelp: widget.onHelp,
        children: [
          SearchField(hint: 'Find a person or job', onChanged: (q) => setState(() => _query = q)),
          Loaded(
              load: (s) async {
                final both = await Future.wait([s.get('/org'), s.get('/auth/me')]);
                return (rowsOf((both[0] as Json)['people']), '${(both[1] as Json)['userId']}');
              },
              builder: (context, data) {
                final (all, id) = data;
                if (_query.isNotEmpty) {
                  final found = all.where((p) =>
                      '${p['name']} ${_job(p)}'.toLowerCase().contains(_query)).toList();
                  return Parts([
                    const SizedBox(height: 10),
                    if (found.isEmpty) const Nothing('Nobody here', 'Try another word')
                    else RowGroup(indent: 66, children: [
                      for (final p in found) _person(context, p, all),
                    ]),
                  ]);
                }
                final me = all.where((p) => p['id'] == id).firstOrNull;
                final top = all.where((p) => p['managerId'] == null ||
                    !all.any((m) => m['id'] == p['managerId'])).toList();
                final boss = all.where((p) => p['id'] == me?['managerId']).toList();
                final mine = all.where((p) => p['managerId'] == id).toList();
                final beside = all.where((p) => p['id'] != id && boss.isNotEmpty &&
                    p['managerId'] == me?['managerId']).toList();
                Iterable<Widget> group(String name, List<Json> people) => [
                      if (people.isNotEmpty) ...[
                        GroupTitle(name, count: people.length > 1 ? people.length : 0),
                        RowGroup(indent: 66, children: [
                          for (final p in people) _person(context, p, all),
                        ]),
                      ],
                    ];
                return Parts([
                  ...group('You report to', boss),
                  ...group('Your team', mine),
                  ...group('With you', beside),
                  ...group('Top of the company', top.where((p) => p['id'] != id).toList()),
                ]);
              }),
        ],
      );
}

class _PersonPage extends StatelessWidget {
  const _PersonPage(this.person, this.all);
  final Json person;
  final List<Json> all;
  @override
  Widget build(BuildContext context) {
    final boss = all.where((p) => p['id'] == person['managerId']).firstOrNull;
    final team = all.where((p) => p['managerId'] == person['id']).toList();
    return JobPage(title: 'Person', actions: const [], children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
        child: Row(children: [
          Monogram('${person['name']}', size: 54),
          const SizedBox(width: 14),
          Expanded(child: Parts([
            Text('${person['name']}', style: AppText.pageTitle),
            Text(_job(person), style: AppText.body),
          ])),
        ]),
      ),
      const GroupTitle('Reports to'),
      if (boss == null) const Nothing('Nobody', 'This is the top', icon: Icons.flag_outlined)
      else RowGroup(children: [_person(context, boss, all)]),
      if (team.isNotEmpty) ...[
        GroupTitle('Their team', count: team.length),
        RowGroup(indent: 66, children: [for (final p in team) _person(context, p, all)]),
      ],
    ]);
  }
}
