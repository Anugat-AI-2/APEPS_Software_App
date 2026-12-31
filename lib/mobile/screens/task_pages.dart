import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../store.dart';
import '../task_words.dart';
import '../theme.dart';
import '../widgets.dart';

/// One task: what it is, how far it is, and everything that happened to it.
class TaskPage extends StatelessWidget {
  const TaskPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final at = '/tasks/${Uri.encodeComponent(id)}';
    return Loaded(
      page: 'Task',
      load: (s) => Future.wait([s.get(at), s.get('$at/events'), s.get('$at/progress')]),
      builder: (context, all) =>
          _page(context, at, all[0] as Json, rowsOf(all[1]), rowsOf(all[2])),
    );
  }

  Widget _page(BuildContext context, String at, Json t, List<Json> events, List<Json> steps) {
    final words = TaskWords.read(t['title'], t['description']);
    final mayChange = mayChangeTask(SampleScope.of(context), t);
    final can = [for (final s in t['allowedTransitions'] as List? ?? const []) '$s'];
    final status = '${t['status']}', progress = numOf(t['progressPct']);
    final (state, tone) = taskStates[status] ?? (status, Tone.grey);

    Future<void> move(String to, String done, {String? note}) => send(context, done: done,
        (s) => s.patch('$at/status', {
              'status': to, 'note': note, if (to == 'closed') 'confirmComplete': true,
            }));
    Future<void> why(String to, String title, String done, List<String> reasons) async {
      final note = await askReason(context, title: title,
          text: 'The other person can read this.', button: 'Save', reasons: reasons);
      if (note != null && context.mounted) await move(to, done, note: note);
    }

    // The next step, then what is less common.
    final main = can.contains('closed')
        ? PrimaryButton(status == 'in_review' ? 'Yes, it is done well' : 'Mark as finished',
            icon: Icons.check_rounded, onPressed: () => move('closed', 'Task finished'))
        : can.contains('in_review')
            ? PrimaryButton('I finished it', icon: Icons.check_rounded,
                onPressed: () => move('in_review', 'Sent for a check'))
            : can.contains('in_progress') && status != 'closed'
                ? PrimaryButton('Start', icon: Icons.play_arrow_rounded,
                    onPressed: () => move('in_progress', 'Started'))
                : null;
    final canReport = t['canReportProgress'] == true && status != 'closed' && status != 'cancelled';
    return JobPage(title: 'Task', actions: [?main], children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(words.title, style: AppText.pageTitle)),
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 12),
        child: Wrap(spacing: 8, runSpacing: 6, children: [
          StatusPill(state, icon: Icons.flag_outlined, tone: tone),
          if (words.priority != TaskWords.normal)
            StatusPill(words.priority, icon: Icons.priority_high_rounded, tone: priorityTone(words.priority)),
          if (t['isOverdue'] == true && status != 'closed') const StatusPill('Late', icon: Icons.schedule_rounded, tone: Tone.red),
        ]),
      ),
      FactCard([
        ('Due', t['deadlineDate'] == null
            ? textOf(t['due'])
            : [plainDate(t['deadlineDate']), if (t['deadlineTime'] != null) '${t['deadlineTime']}'].join(', ')),
        ('Who does it', textOf(t['assigneeName'])),
        ('Given by', t['isSelfAssigned'] == true ? '' : textOf(t['assignerName'])),
        ('Customer', words.customer),
        ('Details', words.details),
        ('Why called off', textOf(t['cancellationRemark'])),
      ]),
      if (mayChange) ...[
        const SizedBox(height: 10),
        QuietButton('Change this task', () => open(context, AddTaskPage(task: t))),
      ],
      const GroupTitle('How far is it?'),
      AppCard(
        child: Parts([
          Text(progress == 0 && status != 'closed' ? 'Not said yet' : '$progress% done',
              style: AppText.row),
          const SizedBox(height: 8),
          ProgressLine(value: progress / 100, color: AppColors.green, track: AppColors.wash),
          if (canReport) ...[
            const SizedBox(height: 12),
            SmallButton('Say how far you are', soft: true,
                onPressed: () => _report(context, at, progress.toInt())),
          ],
        ]),
      ),
      if (can.any((c) => c == 'delayed' || c == 'cancelled' ||
          c == 'in_progress' && status != 'assigned' && main != null || c == 'in_progress' && status == 'closed')) ...[
        const GroupTitle('Something else?'),
        RowGroup(indent: 66, children: [
          if (can.contains('in_progress') && status == 'in_review')
            LinkRow(Icons.undo_rounded, 'Send it back', 'It is not finished yet', tone: Tone.amber,
                onTap: () => why('in_progress', 'What is missing?', 'Sent back',
                    const ['Not complete', 'Please correct it', 'A photo is missing'])),
          if (can.contains('in_progress') && (status == 'closed' || status == 'delayed') &&
              !(status == 'delayed' && main == null))
            LinkRow(Icons.replay_rounded, 'Open it again', 'There is more to do',
                onTap: () => move('in_progress', 'Open again')),
          if (can.contains('delayed'))
            LinkRow(Icons.schedule_rounded, 'It will be late', 'Say why, and by when', tone: Tone.amber,
                onTap: () => _late(context, at, mayChange)),
          if (can.contains('cancelled'))
            LinkRow(Icons.close_rounded, 'Call it off', 'It does not need doing', tone: Tone.red,
                onTap: () => why('cancelled', 'Why is it called off?', 'Task called off',
                    const ['Not needed any more', 'Done another way', 'Given by mistake'])),
        ]),
      ],
      const GroupTitle('What happened'),
      RowGroup(indent: 66, children: [
        for (final (at, icon, title, text) in [
          for (final p in steps)
            ('${p['reportedAt']}', Icons.trending_up_rounded, '${p['percent']}% done',
                [textOf(p['comment']), '${p['reportedByName']}'].where((x) => x.isNotEmpty).join(', ')),
          for (final e in events)
            ('${e['recordedAt']}', Icons.flag_outlined,
                e['fromStatus'] == null
                    ? t['isSelfAssigned'] == true ? 'Added' : 'Given' : taskStates[e['toStatus']]?.$1 ?? '${e['toStatus']}',
                [if (e['fromStatus'] != null) textOf(e['note']), textOf(e['actorName'])].where((x) => x.isNotEmpty).join(', ')),
        ]..sort((a, b) => b.$1.compareTo(a.$1)))
          CompactRow(
              leading: IconTile(icon, tone: Tone.grey, size: 40),
              title: title,
              text: '${momentText(at)}${text.isEmpty ? '' : ', $text'}'),
      ]),
    ]);
  }

  /// Only whoever gave the task may move its day. Everybody else says the new
  /// day in the note, for them to read.
  Future<void> _late(BuildContext page, String at, bool mayMove) async {
    final said = await showModalBottomSheet<(String, DateTime?)>(
        context: page, isScrollControlled: true, useSafeArea: true,
        builder: (_) => const _LateSheet());
    if (said == null || !page.mounted) return;
    final (why, day) = said;
    await send(page,
        done: day == null ? 'Saved. They can see why.' : 'Saved: ready by ${shortDate(day)}',
        (s) async {
      if (day != null && mayMove) await s.patch(at, {'deadlineDate': isoDay(day)});
      await s.patch('$at/status', {
        'status': 'delayed',
        'note': day == null ? why : '$why. New date: ${longDate(day)}',
      });
    });
  }

  Future<void> _report(BuildContext page, String at, int now) async {
    final said = await showModalBottomSheet<(int, String)>(
        context: page, isScrollControlled: true, useSafeArea: true,
        builder: (_) => _ProgressSheet(now));
    if (said == null || !page.mounted) return;
    await send(page, done: 'Saved: ${said.$1}% done',
        (s) => s.post('$at/progress', {
              'percent': said.$1, 'comment': said.$2.isEmpty ? null : said.$2,
            }));
  }
}

class _ProgressSheet extends StatefulWidget {
  const _ProgressSheet(this.now);
  final int now;
  @override
  State<_ProgressSheet> createState() => _ProgressSheetState();
}

class _ProgressSheetState extends State<_ProgressSheet> {
  late double _value = widget.now.toDouble();
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Parts([
          const Text('How far are you?', style: AppText.pageTitle),
          const SizedBox(height: 8),
          Text('${_value.round()}%', style: AppText.display, textAlign: TextAlign.center),
          Slider(
              value: _value, max: 100, divisions: 20, label: '${_value.round()}%',
              onChanged: (v) => setState(() => _value = v)),
          LabelField('A note (optional)', _note),
          PrimaryButton('Save', icon: Icons.check_rounded,
              onPressed: () =>
                  Navigator.of(context).pop((_value.round(), _note.text.trim()))),
        ]),
      );
}

class _LateSheet extends StatefulWidget {
  const _LateSheet();
  @override
  State<_LateSheet> createState() => _LateSheetState();
}

class _LateSheetState extends State<_LateSheet> {
  static const _reasons = [
    'Waiting for the customer', 'Waiting for somebody here', 'Papers are not ready',
    'The machine is not here', 'Too much other work', 'Personal reason',
  ];
  final _note = TextEditingController();
  String _why = '';
  DateTime? _day;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final why = [_why, _note.text.trim()].where((t) => t.isNotEmpty).join(': ');
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Parts([
        const Text('Why will it be late?', style: AppText.pageTitle),
        const Text('The other person can read this.', style: AppText.body),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in _reasons)
            ChoicePill(r, selected: _why == r, onTap: () => setState(() => _why = r)),
        ]),
        const SizedBox(height: 14),
        LabelField('A note (optional)', _note, onChanged: () => setState(() {})),
        PickField('When will it be ready?', _day == null ? null : longDate(_day!),
            hint: 'I do not know yet', icon: Icons.event_rounded, onTap: () async {
          final d = await pickDay(context, now: _day);
          if (d != null && mounted) setState(() => _day = d);
        }),
        PrimaryButton(why.isEmpty ? 'Choose a reason' : 'Save',
            onPressed: why.isEmpty ? null : () => Navigator.of(context).pop((why, _day))),
      ]),
    );
  }
}

/// A task for yourself or for somebody else, or one that is changed.
class AddTaskPage extends StatefulWidget {
  const AddTaskPage({super.key, this.task});
  final Json? task;
  @override
  State<AddTaskPage> createState() => _AddTaskPageState();
}

class _AddTaskPageState extends State<AddTaskPage> {
  late final _was = TaskWords.read(widget.task?['title'], widget.task?['description']);
  late final _title = TextEditingController(text: _was.title);
  late final _customer = TextEditingController(text: _was.customer);
  late final _more = TextEditingController(text: _was.details);
  late String _priority = _was.priority;
  Choice<String>? _who;
  late DateTime? _day = widget.task?['deadlineDate'] == null
      ? null : dayOf(widget.task!['deadlineDate']);
  late String? _time = widget.task?['deadlineTime'] as String?;

  @override
  void dispose() {
    for (final c in [_title, _customer, _more]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final people = await _people(context);
    if (people == null || !mounted) return;
    final who = await pickOne(context, 'Who should do it?',
        [const Choice('', 'Me'), ...people]);
    if (who != null) setState(() => _who = who.value.isEmpty ? null : who);
  }

  Future<void> _save() {
    final words = TaskWords(_title.text.trim(), priority: _priority,
        customer: _customer.text.trim(), details: _more.text.trim());
    final day = _day == null ? null : isoDay(_day!), time = _day == null ? null : _time;
    final old = widget.task;
    if (old == null) {
      return send(context, close: true,
          done: _who == null ? 'Task added' : 'Given to ${_who!.title}',
          (s) => s.post('/tasks', {
                'title': words.asTitle, 'assigneeId': _who?.value,
                'description': words.asDescription, 'deadlineDate': day, 'deadlineTime': time,
              }));
    }
    // A day that has passed may stay as it is, but may not be sent again.
    return send(context, close: true, done: 'Task saved',
        (s) => s.patch('/tasks/${Uri.encodeComponent('${old['id']}')}', {
              'title': words.asTitle,
              'description': words.asDescription ?? const Cleared(),
              if (day != old['deadlineDate']) 'deadlineDate': day ?? const Cleared(),
              if (time != old['deadlineTime']) 'deadlineTime': time ?? const Cleared(),
            }));
  }

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().isNotEmpty, today = SampleModel.today;
    final quick = {
      'Today': today, 'Tomorrow': SampleModel.inDays(1),
      // Sunday closes the week, as on the website.
      'This week': SampleModel.inDays(DateTime.sunday - today.weekday),
    };
    final picked = _day == null
        ? 'No date'
        : quick.entries.where((e) => e.value == _day).firstOrNull?.key;
    return JobPage(title: widget.task == null ? 'New task' : 'Change this task', actions: [
      PrimaryButton(
          !ready ? 'Write what to do' : widget.task != null
              ? 'Save the changes' : _who == null ? 'Save task' : 'Give to ${_who!.title.split(' ').first}',
          onPressed: ready ? _save : null),
    ], children: [
      LabelField('What needs doing?', _title, onChanged: () => setState(() {})),
      if (widget.task == null)
        PickField('Who should do it?', _who?.title ?? 'Me', onTap: _pick),
      const _Ask('How urgent is it?'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in TaskWords.priorities)
          ChoicePill(p, selected: _priority == p, onTap: () => setState(() => _priority = p)),
      ]),
      const SizedBox(height: 16),
      const _Ask('By which day?'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in quick.entries)
          ChoicePill(e.key, selected: picked == e.key, onTap: () => setState(() => _day = e.value)),
        ChoicePill(picked == null ? shortDate(_day!) : 'Another day',
            opens: true, selected: picked == null, onTap: () async {
          final d = await pickDay(context, now: (_day?.isBefore(today) ?? true) ? today : _day);
          if (d != null && mounted) setState(() => _day = d);
        }),
        ChoicePill('No date', selected: picked == 'No date', onTap: () => setState(() => _day = null)),
      ]),
      const SizedBox(height: 16),
      if (_day != null)
        PickField('At what time? (optional)', _time, icon: Icons.schedule_rounded, onTap: () async {
          final t = await pickTime(context);
          if (t != null && mounted) setState(() => _time = t);
        }),
      LabelField('For which customer? (optional)', _customer, hint: 'Company name'),
      LabelField('More details (optional)', _more, lines: 3),
    ]);
  }
}

class _Ask extends StatelessWidget {
  const _Ask(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8), child: Text(text, style: AppText.row));
}

Future<List<Choice<String>>?> _people(BuildContext context) async {
  final model = SampleScope.of(context);
  try {
    return [
      for (final p in rowsOf(await model.store.get('/tasks/assignees')))
        if (p['userId'] != model.personId)
          Choice('${p['userId']}', '${p['name']}', roleName('${p['roleCode']}')),
    ];
  } on ApiProblem catch (e) {
    if (context.mounted) showNote(context, e.text);
    return null;
  }
}

/// A new meeting, or one that is changed or called off.
class MeetingPage extends StatefulWidget {
  const MeetingPage({super.key, this.meeting, this.day});
  final Json? meeting;
  final DateTime? day;
  @override
  State<MeetingPage> createState() => _MeetingPageState();
}

class _MeetingPageState extends State<MeetingPage> {
  late final _title = TextEditingController(text: textOf(widget.meeting?['title']));
  late final _place = TextEditingController(text: textOf(widget.meeting?['location']));
  late final _about = TextEditingController(text: textOf(widget.meeting?['agenda']));
  late DateTime _day = widget.meeting?['date'] == null
      ? widget.day ?? SampleModel.today : dayOf(widget.meeting!['date']);
  late String? _time = widget.meeting?['time'] as String?;
  late final Set<String> _who = {
    for (final a in widget.meeting?['attendees'] as List? ?? const []) '$a',
  };

  @override
  void dispose() {
    for (final c in [_title, _place, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final people = await _people(context);
    if (people == null || !mounted) return;
    await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, useSafeArea: true,
        builder: (_) => StatefulBuilder(
            builder: (sheet, again) => ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Who should come?', style: AppText.pageTitle),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView(shrinkWrap: true, children: [
                        for (final p in people)
                          CheckboxListTile(
                              value: _who.contains(p.value),
                              title: Text(p.title, style: AppText.row),
                              subtitle: Text(p.text, style: AppText.meta),
                              onChanged: (on) => again(() =>
                                  on! ? _who.add(p.value) : _who.remove(p.value))),
                      ]),
                    ),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                        child: PrimaryButton('Done', onPressed: () => Navigator.of(sheet).pop())),
                  ]),
                )));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Without a time or place the server makes one up, so both are asked for.
    final old = widget.meeting, missing = _title.text.trim().isEmpty
        ? 'Give it a name'
        : _time == null
            ? 'Choose a time'
            : _place.text.trim().isEmpty ? 'Say where it is' : null;
    return JobPage(title: old == null ? 'New meeting' : 'Meeting', actions: [
      PrimaryButton(missing ?? 'Save meeting',
          onPressed: missing != null
              ? null
              : () => send(context, close: true, done: 'Meeting saved', (s) {
                  final what = {
                    'title': _title.text.trim(), 'date': isoDay(_day), 'time': _time,
                    'location': _place.text.trim(), 'agenda': _about.text.trim(),
                    'attendees': _who.toList(),
                  };
                  if (old != null) return s.patch('/meetings/${old['id']}', what);
                  what.removeWhere((_, v) => v == '');
                  return s.post('/meetings', what);
                })),
    ], children: [
      LabelField('What is it about?', _title, onChanged: () => setState(() {})),
      PickField('Day', longDate(_day), icon: Icons.event_rounded, onTap: () async {
        final d = await pickDay(context, now: _day);
        if (d != null) setState(() => _day = d);
      }),
      PickField('Time', _time, icon: Icons.schedule_rounded, onTap: () async {
        final t = await pickTime(context);
        if (t != null) setState(() => _time = t);
      }),
      LabelField('Where?', _place, onChanged: () => setState(() {}),
          hint: 'A room, a site, or "On the phone"'),
      PickField('Who should come?', _who.isEmpty
          ? null : '${_who.length} ${_who.length == 1 ? 'person' : 'people'}',
          icon: Icons.groups_outlined, onTap: _pick),
      LabelField('What to talk about (optional)', _about, lines: 3),
      if (old != null)
        TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () => send(context, close: true, done: 'Meeting called off',
                (s) => s.patch('/meetings/${old['id']}', {'status': 'CANCELLED'})),
            child: const Text('Call off this meeting')),
    ]);
  }
}
