import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';

/// What HR wrote for a day.
(Tone, String)? dayMeaning(Json d) => switch (d['absenceCode']) {
      'PP' => d['isLate'] == true ? (Tone.amber, 'Present, came late') : (Tone.green, 'Present'),
      'HLD' => (Tone.grey, 'Holiday'),
      'CL' => (Tone.blue, 'Casual leave'),
      'SL' => (Tone.blue, 'Sick leave'),
      'EL' => (Tone.blue, 'Earned leave'),
      'CO' => (Tone.blue, 'Comp off'),
      'LWP' => (Tone.red, 'Leave without pay'),
      null => null,
      final other => (Tone.grey, '$other'),
    };

/// One person's month with what each colour means.
class MonthOfDays extends StatelessWidget {
  const MonthOfDays(this.month, this.days, {super.key, this.onTap});
  final DateTime month;
  final List<Json> days;
  final ValueChanged<Json>? onTap;
  @override
  Widget build(BuildContext context) {
    final byDay = {for (final d in days) dayOf(d['workDate']).day: d};
    int count(Tone t) => days.where((d) => dayMeaning(d)?.$1 == t).length;
    return Parts([
      MonthCalendar(month,
          marks: {for (final e in byDay.entries) e.key: ?dayMeaning(e.value)},
          onTap: onTap == null
              ? null
              : (day) => byDay[day] == null
                  ? showNote(context, 'HR has not marked this day.')
                  : onTap!(byDay[day]!)),
      CalendarKey([
        (Tone.green, 'Present ${count(Tone.green)}'),
        (Tone.amber, 'Late ${count(Tone.amber)}'),
        (Tone.blue, 'Leave ${count(Tone.blue)}'),
        (Tone.red, 'Without pay ${count(Tone.red)}'),
        (Tone.grey, 'Holiday ${count(Tone.grey)}'),
      ]),
    ]);
  }
}

/// How much leave is left, by kind.
class LeaveLeft extends StatelessWidget {
  const LeaveLeft(this.rows, {super.key});
  final List<Json> rows;
  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? const Nothing('No leave is added yet', 'HR adds it for the year')
      : RowGroup(indent: 66, children: [
          for (final b in rows)
            CompactRow(
                leading: const IconTile(Icons.beach_access_outlined, size: 40),
                title: '${b['label']}',
                text: numOf(b['takenDays']) == 0
                    ? 'None taken' : '${numOf(b['takenDays'])} taken',
                trailing: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text('${numOf(b['balance'])} left', style: AppText.row))),
        ]);
}

(IconData, Tone, String) _answer(Json l) {
  final gm = l['gmApprovalStatus'] ?? l['gm_approval_status'];
  final hr = l['hrApprovalStatus'] ?? l['hr_approval_status'];
  return gm == 'rejected' || hr == 'rejected'
      ? (Icons.close_rounded, Tone.red, 'Not approved')
      : hr == 'approved'
          ? (Icons.check_rounded, Tone.green, 'Approved')
          : (Icons.schedule_rounded, Tone.amber,
              gm == 'approved' ? 'Manager said yes, now with HR' : 'Waiting for the manager');
}

/// Leave somebody asked for, and what came of it.
class LeaveList extends StatelessWidget {
  const LeaveList(this.rows, {super.key});
  final List<Json> rows;
  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? const Nothing('No leave asked for', 'Requests show up here',
          icon: Icons.beach_access_outlined)
      : RowGroup(indent: 66, children: [for (final l in rows) _row(l)]);

  Widget _row(Json l) {
    final from = dayOf(l['startDate'] ?? l['start_date']);
    final until = dayOf(l['endDate'] ?? l['end_date']);
    final (icon, tone, said) = _answer(l);
    final why = textOf(l['gmNote'] ?? l['gm_note'] ?? l['hrNote'] ?? l['hr_note']);
    return CompactRow(
        leading: IconTile(icon, tone: tone, size: 40),
        title: '${leaveNames[l['leaveType'] ?? l['leave_type']] ?? 'Leave'}, '
            '${shortDate(from)}${until == from ? '' : ' to ${shortDate(until)}'}',
        text: tone == Tone.red && why.isNotEmpty ? '$said: $why' : said);
  }
}

/// Your month, leave left, and what you asked for.
class LeavePage extends StatefulWidget {
  const LeavePage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  DateTime _month = thisMonth;
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Attendance and leave',
        subtitle: 'Something wrong? Tap the day',
        onHelp: widget.onHelp,
        footer: PrimaryButton('Apply for leave',
            icon: Icons.beach_access_outlined, onPressed: () => showApplyLeave(context)),
        children: [
          MonthSwitch(_month, onChanged: (m) => setState(() => _month = m)),
          Loaded(
              about: _month,
              load: (s) async =>
                  rowsOf(await s.get('/hr/attendance?year=${_month.year}&month=${_month.month}')),
              builder: (context, days) => MonthOfDays(_month, days,
                  onTap: (d) => _day(context, d))),
          const GroupTitle('Leave left'),
          Loaded(
              load: (s) => Future.wait([
                    s.get('/hr/leave-balance'), s.get('/hr/leave-requests?queue=mine'),
                    s.get('/hr/regularisation-requests?queue=mine'),
                  ]),
              builder: (context, all) => Parts([
                    LeaveLeft(rowsOf(all[0])),
                    const GroupTitle('What you asked for'),
                    LeaveList(rowsOf(all[1])),
                    if (rowsOf(all[2]) case final fixes when fixes.isNotEmpty) ...[
                      const GroupTitle('Days to correct'),
                      RowGroup(indent: 66, children: [
                        for (final f in fixes)
                          CompactRow(
                              leading: IconTile(Icons.edit_calendar_outlined, size: 40,
                                  tone: switch (f['status']) {
                                    'approved' => Tone.green, 'rejected' => Tone.red, _ => Tone.amber,
                                  }),
                              title: [
                                for (final d in f['days'] as List? ?? const []) shortDate(dayOf(d)),
                              ].join('; '),
                              text: '${leaveNames[f['leaveTypeCode']] ?? 'Leave'}, ${switch (f['status']) {
                                'approved' => 'corrected', 'rejected' => 'not accepted',
                                _ => 'waiting for HR',
                              }}'),
                      ]),
                    ],
                  ])),
        ],
      );

  Future<void> _day(BuildContext context, Json d) async {
    final day = dayOf(d['workDate']), said = dayMeaning(d);
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _CorrectSheet(d, shortDate(day), said?.$2 ?? 'Not marked', context));
  }
}

class _CorrectSheet extends StatefulWidget {
  const _CorrectSheet(this.day, this.date, this.said, this.page);
  final Json day;
  final String date, said;
  final BuildContext page;
  @override
  State<_CorrectSheet> createState() => _CorrectSheetState();
}

class _CorrectSheetState extends State<_CorrectSheet> {
  final _why = TextEditingController();
  String _kind = 'cl';

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asked = (widget.day['leaveStatus'] ?? 'not_applicable') != 'not_applicable';
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Parts([
        Text(widget.date, style: AppText.pageTitle),
        Text(widget.said, style: AppText.body),
        const SizedBox(height: 16),
        if (asked)
          const Notice(Icons.schedule_rounded, 'You already asked HR about this day.',
              tone: Tone.amber)
        else ...[
          const Text('Was it leave? Ask HR to correct it', style: AppText.title),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in leaveNames.entries)
              if (e.key != 'lwp')
                _pill(e.value, e.key),
          ]),
          const SizedBox(height: 16),
          LabelField('What happened?', _why, onChanged: () => setState(() {})),
          PrimaryButton('Send to HR', icon: Icons.send_rounded,
              onPressed: _why.text.trim().isEmpty
                  ? null
                  : () {
                      final why = _why.text.trim(), kind = _kind;
                      Navigator.of(context).pop();
                      send(widget.page, done: 'Sent to HR',
                          (s) => s.post('/hr/regularisation-requests', {
                                'dayIds': [widget.day['id']], 'leaveTypeCode': kind, 'reason': why,
                              }));
                    }),
        ],
      ]),
    );
  }

  Widget _pill(String label, String code) => ChoiceChip(
      label: Text(label, style: AppText.button.copyWith(
          color: _kind == code ? Colors.white : AppColors.ink)),
      selected: _kind == code,
      showCheckmark: false,
      selectedColor: AppColors.navy,
      backgroundColor: Colors.white,
      onSelected: (_) => setState(() => _kind = code));
}

// ---- Staff directory ----

class DirectoryPage extends StatefulWidget {
  const DirectoryPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  State<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'Staff directory',
        subtitle: 'Tap a person to see their days and leave',
        onHelp: widget.onHelp,
        children: [
          SearchField(hint: 'Find a person or job', onChanged: (q) => setState(() => _query = q)),
          Loaded(
              load: (s) async => rowsOf(await s.get('/hr/admin/employees')),
              builder: (context, all) {
                final found = all
                    .where((p) => '${p['name']} ${roleName('${p['role_code']}')} ${p['unit_name']}'
                        .toLowerCase()
                        .contains(_query))
                    .toList();
                String at(Json p) => '${p['unit_name'] ?? 'Head office'}';
                return Parts([
                  if (found.isEmpty) ...[
                    const SizedBox(height: 10),
                    const Nothing('Nobody here', 'Try another word'),
                  ],
                  for (final place in {for (final p in found) at(p)}) ...[
                    GroupTitle(place),
                    RowGroup(indent: 66, children: [
                      for (final p in found)
                        if (at(p) == place)
                          LinkRow(Icons.person_rounded, '${p['name']}', roleName('${p['role_code']}'),
                              leading: Monogram('${p['name']}', size: 40),
                              onTap: () => open(context, StaffPage(p))),
                    ]),
                  ],
                ]);
              }),
        ],
      );
}

class StaffPage extends StatefulWidget {
  const StaffPage(this.person, {super.key});
  final Json person;
  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  DateTime _month = thisMonth;

  Future<void> _extraLeave() async {
    final model = SampleScope.of(context), who = widget.person;
    List<Json> kinds;
    try {
      kinds = rowsOf(await model.store.get('/hr/leave-types'));
    } on ApiProblem catch (e) {
      if (mounted) showNote(context, e.text);
      return;
    }
    if (!mounted) return;
    final kind = await pickOne(context, 'Which leave?', [
      for (final k in kinds)
        // Leave without pay has no days to give.
        if (!'${k['label']}'.toLowerCase().contains('without pay'))
          Choice('${k['code']}', '${k['label']}', '', Icons.beach_access_outlined),
    ]);
    if (kind == null || !mounted) return;
    final given = await showModalBottomSheet<(double, String)>(
        context: context, isScrollControlled: true, useSafeArea: true,
        builder: (_) => _GiveDays(kind.title, '${who['name']}'));
    if (given == null || !mounted) return;
    final (days, why) = given;
    await send(context,
        done: '${numOf('$days')} ${days == 1 ? 'day' : 'days'} given to ${who['name']}',
        (s) => s.post('/hr/leave-balance/grant', {
              'employeeId': who['id'], 'leaveTypeCode': kind.value, 'amount': days, 'note': why,
            }));
  }

  Future<void> _shift() async {
    final store = SampleScope.of(context).store;
    List<Json> shifts;
    try {
      shifts = rowsOf(await store.get('/hr/shifts'));
    } on ApiProblem catch (e) {
      if (mounted) showNote(context, e.text);
      return;
    }
    if (!mounted) return;
    if (shifts.isEmpty) return showNote(context, 'Add a shift first, in Leave and shifts.');
    final s = await pickOne(context, 'Which shift?', [
      for (final s in shifts) Choice('${s['id']}', '${s['label']}', shiftTimes(s)),
    ]);
    if (s == null || !mounted) return;
    final at = '/hr/employees/${widget.person['id']}/shift';
    final model = SampleScope.of(context);
    var wrong = await model.send((x) => x.put(at, {'shiftProfileId': s.value}));
    // Somebody's first shift also needs the day they joined.
    if (wrong != null && wrong.toLowerCase().contains('dateofjoining') && mounted) {
      final day = await showDatePicker(
          context: context,
          helpText: 'When did they join?',
          initialDate: SampleModel.today,
          firstDate: DateTime(1980),
          lastDate: SampleModel.inDays(60));
      if (day == null) return;
      wrong = await model.send(
          (x) => x.put(at, {'shiftProfileId': s.value, 'dateOfJoining': isoDay(day)}));
    }
    if (mounted) showNote(context, wrong ?? 'Shift saved: ${s.title}');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person, id = p['id'];
    return JobPage(title: 'Staff', actions: const [], children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
        child: Row(children: [
          Monogram('${p['name']}', size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Parts([
              Text('${p['name']}', style: AppText.pageTitle),
              Text('${roleName('${p['role_code']}')}, ${p['unit_name'] ?? 'Head office'}',
                  style: AppText.body),
            ]),
          ),
        ]),
      ),
      RowGroup(indent: 66, children: [
        if (SampleScope.of(context).may('leave.configure'))
          LinkRow(Icons.schedule_rounded, 'Give a shift', 'When their day starts and ends',
              onTap: _shift),
        // Nobody adds leave for themselves.
        if (SampleScope.of(context).may('leave.grant') && id != SampleScope.of(context).personId)
          LinkRow(Icons.more_time_rounded, 'Give extra leave', 'Like a day off for working on Sunday',
              onTap: _extraLeave),
        if (SampleScope.of(context).may('leave.configure') && id != SampleScope.of(context).personId)
          LinkRow(Icons.edit_calendar_outlined, 'Leave days in a year', 'Different from everyone else',
              onTap: () => open(context, _YearDays(p))),
        LinkRow(Icons.history_rounded, 'Changes to their leave', 'Who gave days, and why',
            onTap: () => open(context, _LeaveHistory(p))),
      ]),
      const SizedBox(height: 6),
      MonthSwitch(_month, onChanged: (m) => setState(() => _month = m)),
      Loaded(
          about: _month,
          load: (s) async => rowsOf(await s.get(
              '/hr/attendance?employeeId=$id&year=${_month.year}&month=${_month.month}')),
          builder: (context, days) => MonthOfDays(_month, days)),
      const GroupTitle('Leave left'),
      Loaded(
          load: (s) => Future.wait([
                s.get('/hr/leave-balance?employeeId=$id'),
                s.get('/hr/admin/employees/$id/documents'),
              ]),
          builder: (context, all) => Parts([
                LeaveLeft(rowsOf(all[0])),
                const GroupTitle('Leave they asked for'),
                LeaveList(rowsOf((all[1] as Json)['leaveRequests'])),
              ])),
    ]);
  }
}

/// How many days of each leave this person gets in a year.
class _YearDays extends StatefulWidget {
  const _YearDays(this.person);
  final Json person;
  @override
  State<_YearDays> createState() => _YearDaysState();
}

class _YearDaysState extends State<_YearDays> {
  final _boxes = <String, TextEditingController>{}, _why = TextEditingController();

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Leave days in a year',
      load: (s) async => [
            for (final b in rowsOf(await s.get('/hr/leave-balance?employeeId=${widget.person['id']}')))
              if (b['annualEntitlement'] != null) b,
          ],
      builder: (context, all) {
        for (final b in all) {
          _boxes['${b['code']}'] ??= TextEditingController(text: '${numOf(b['annualEntitlement'])}');
        }
        num? at(Json b) => num.tryParse(_boxes['${b['code']}']!.text);
        final changed = all.where((b) => at(b) != numOf(b['annualEntitlement'])).toList();
        final good = all.every((b) => (at(b) ?? -1) >= 0), why = _why.text.trim();
        return JobPage(
          title: 'Leave days in a year',
          actions: [
            PrimaryButton(
                changed.isEmpty ? 'Nothing changed' : why.isEmpty ? 'Write why' : 'Save the days',
                onPressed: changed.isEmpty || !good || why.isEmpty
                    ? null
                    : () => send(context, close: true, done: 'Leave days saved for ${widget.person['name']}',
                        (s) => s.post('/hr/leave-balance/override-bulk', {
                              'employeeId': widget.person['id'], 'reason': why,
                              'overrides': [
                                for (final b in changed)
                                  {'leaveTypeCode': b['code'], 'annualEntitlement': at(b)},
                              ],
                            }))),
          ],
          children: [
            Text('${widget.person['name']}', style: AppText.pageTitle),
            const SizedBox(height: 14),
            for (final b in all)
              LabelField('${b['label']}', _boxes['${b['code']}']!, number: true,
                  help: b['isOverridden'] == true ? 'Set only for them.' : 'Same as everyone now.',
                  onChanged: () => setState(() {})),
            LabelField('Why is it different?', _why, hint: 'Agreed when they joined',
                onChanged: () => setState(() {})),
          ],
        );
      });
}

class _LeaveHistory extends StatelessWidget {
  const _LeaveHistory(this.person);
  final Json person;
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Changes to their leave',
      load: (s) async => rowsOf(await s.get('/hr/leave-balance/history?employeeId=${person['id']}')),
      builder: (context, all) => JobPage(title: 'Changes to their leave', actions: const [], children: [
            if (all.isEmpty)
              const Nothing('No changes yet', 'Extra days show up here')
            else
              RowGroup(indent: 66, children: [
                for (final h in all)
                  if (h['detail'] case final Json d)
                    CompactRow(
                        leading: const IconTile(Icons.beach_access_outlined, tone: Tone.blue, size: 40),
                        title: d['amount'] == null
                            ? 'Days in a year changed'
                            : '${numOf(d['amount'])} ${numOf(d['amount']) == 1 ? 'day' : 'days'}, '
                                '${leaveNames[d['leaveTypeCode']] ?? textOf(d['leaveTypeCode'])}',
                        text: [
                          textOf(d['note'] ?? d['reason']),
                          'by ${textOf(h['actorName'])}, ${momentText(h['recordedAt'])}',
                        ].where((t) => t.isNotEmpty).join(', ')),
              ]),
          ]));
}

/// How many days, and what for.
class _GiveDays extends StatefulWidget {
  const _GiveDays(this.kind, this.who);
  final String kind, who;
  @override
  State<_GiveDays> createState() => _GiveDaysState();
}

class _GiveDaysState extends State<_GiveDays> {
  final _why = TextEditingController();
  double _days = 1;

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final why = _why.text.trim();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.kind, style: AppText.pageTitle),
        Text('For ${widget.who}, on top of what is left', style: AppText.body),
        const SizedBox(height: 14),
        const Text('How many days?', style: AppText.row),
        const SizedBox(height: 6),
        PillRow(const ['Half', '1', '2', '3', '4', '5'],
            selected: _days == 0.5 ? 'Half' : '${_days.round()}',
            onTap: (v) => setState(() => _days = v == 'Half' ? 0.5 : double.parse(v))),
        const SizedBox(height: 14),
        LabelField('What is it for?', _why, hint: 'Worked on Sunday',
            onChanged: () => setState(() {})),
        PrimaryButton(why.isEmpty ? 'Write what it is for' : 'Give the days',
            icon: Icons.check_rounded,
            onPressed: why.isEmpty ? null : () => Navigator.of(context).pop((_days, why))),
      ]),
    );
  }
}

String shiftTimes(Json s) {
  String at(Object? t) {
    final [h, m, ...] = '$t'.split(':').map(int.parse).toList();
    return clock(h, m);
  }
  return '${at(s['startTime'])} to ${at(s['endTime'])}, ${s['graceMinutes'] ?? 0} minutes late is fine';
}

// ---- Leave and shift rules ----

class LeaveRulesPage extends StatelessWidget {
  const LeaveRulesPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) {
    final may = SampleScope.of(context).may('leave.configure');
    return CompactPage(
        title: 'Leave and shifts',
        subtitle: 'The rules for everybody',
        onHelp: onHelp,
        children: [
          Loaded(
              load: (s) => Future.wait([s.get('/hr/leave-types'), s.get('/hr/shifts')]),
              builder: (context, all) => Parts([
                    const GroupTitle('Leave for one year'),
                    RowGroup(indent: 66, children: [
                      for (final t in rowsOf(all[0]))
                        LinkRow(Icons.beach_access_outlined, '${t['label']}',
                            t['annualEntitlement'] == null
                                ? t['code'] == 'LWP' || '${t['label']}'.contains('without pay')
                                    ? 'No limit, the day is not paid'
                                    : 'Earned by working on a day off'
                                : '${numOf(t['annualEntitlement'])} days a year',
                            onTap: !may || t['annualEntitlement'] == null
                                ? null
                                : () => _days(context, t)),
                    ]),
                    GroupTitle('Shifts', action: may ? 'Add a shift' : null,
                        onAction: () => open(context, const _AddShift())),
                    if (rowsOf(all[1]).isEmpty)
                      const Nothing('No shifts yet', 'Add one, then give it to people',
                          icon: Icons.schedule_rounded)
                    else
                      RowGroup(indent: 66, children: [
                        for (final s in rowsOf(all[1]))
                          CompactRow(
                              leading: const IconTile(Icons.schedule_rounded, tone: Tone.amber, size: 40),
                              title: '${s['label']}',
                              text: shiftTimes(s)),
                      ]),
                    const SizedBox(height: 12),
                    const Text('To give somebody a shift, open them in the Staff directory.',
                        style: AppText.meta, textAlign: TextAlign.center),
                  ])),
        ],
      );
  }

  Future<void> _days(BuildContext page, Json type) async {
    final days = TextEditingController(text: '${numOf(type['annualEntitlement'])}');
    final value = await showModalBottomSheet<double>(
        context: page,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheet) => Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 0, 20, 20 + MediaQuery.viewInsetsOf(sheet).bottom),
              child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${type['label']}', style: AppText.pageTitle),
                const SizedBox(height: 12),
                LabelField('Days for one year', days, number: true,
                    help: 'This is for everybody from now on.'),
                PrimaryButton('Save', icon: Icons.check_rounded,
                    onPressed: () => Navigator.of(sheet).pop(double.tryParse(days.text))),
              ]),
            ));
    if (value == null || !page.mounted) return;
    await send(page, done: '${type['label']}: ${numOf(days.text)} days a year',
        (s) => s.post('/hr/leave-types/entitlement',
            {'leaveTypeCode': type['code'], 'annualEntitlement': value}));
  }
}

class _AddShift extends StatefulWidget {
  const _AddShift();
  @override
  State<_AddShift> createState() => _AddShiftState();
}

class _AddShiftState extends State<_AddShift> {
  final _name = TextEditingController(), _late = TextEditingController(text: '10');
  TimeOfDay _from = const TimeOfDay(hour: 9, minute: 30), _to = const TimeOfDay(hour: 18, minute: 30);

  @override
  void dispose() {
    _name.dispose();
    _late.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _name.text.trim().isNotEmpty && int.tryParse(_late.text) != null;
    String iso(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    Widget time(String label, TimeOfDay t, ValueChanged<TimeOfDay> set) =>
        PickField(label, clock(t.hour, t.minute), icon: Icons.schedule_rounded, onTap: () async {
          final now = await showTimePicker(context: context, initialTime: t);
          if (now != null) setState(() => set(now));
        });
    return JobPage(title: 'Add a shift', actions: [
      PrimaryButton(ready ? 'Save shift' : 'Give it a name',
          onPressed: !ready
              ? null
              : () => send(context, close: true, done: 'Shift added',
                  (s) => s.post('/hr/shifts', {
                        'label': _name.text.trim(), 'startTime': iso(_from), 'endTime': iso(_to),
                        'graceMinutes': int.parse(_late.text),
                      }))),
    ], children: [
      LabelField('Name, like "Workshop"', _name, onChanged: () => setState(() {})),
      time('Starts at', _from, (t) => _from = t),
      time('Ends at', _to, (t) => _to = t),
      LabelField('Minutes late that are fine', _late, number: true, onChanged: () => setState(() {})),
    ]);
  }
}

// ---- Your own joining papers ----

class MyPapersPage extends StatelessWidget {
  const MyPapersPage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  static const _papers = {
    'photo': ('Photo', Icons.portrait_rounded, 'A clear photo of your face'),
    'marksheet': ('Marksheet', Icons.school_outlined, 'Your last one'),
    'aadhaar': ('Aadhaar', Icons.badge_outlined, 'Front and back in one PDF, or a photo'),
    'pan': ('PAN', Icons.credit_card_rounded, 'A photo of the card'),
  };

  @override
  Widget build(BuildContext context) => CompactPage(
        title: 'My papers',
        subtitle: 'HR checks each one',
        onHelp: onHelp,
        children: [
          const Notice(Icons.lock_outline_rounded, 'Only you and HR can see these.',
              tone: Tone.blue),
          Loaded(
              load: (s) async => rowsOf(await s.get('/hr/onboarding/documents')),
              builder: (context, all) {
                Json? of(String kind) => all.where((d) => d['docType'] == kind).firstOrNull;
                return RowGroup(indent: 66, children: [
                  for (final e in _papers.entries)
                    if (of(e.key) case final d)
                      CompactRow(
                          leading: IconTile(e.value.$2, size: 40, tone: switch (d?['status']) {
                            'verified' => Tone.green, 'rejected' => Tone.red,
                            null => Tone.grey, _ => Tone.amber,
                          }),
                          title: e.value.$1,
                          textColor: d?['status'] == 'rejected' ? AppColors.red : null,
                          text: switch (d?['status']) {
                            'verified' => 'HR checked it',
                            'rejected' => 'Sent back: ${textOf(d!['rejectionReason'])}',
                            null => e.value.$3,
                            _ => 'HR is checking it. Tap to take it back',
                          },
                          onTap: d?['status'] != 'uploaded'
                              ? null : () => _takeBack(context, '${d!['id']}', e.value.$1),
                          trailing: d?['status'] == 'verified'
                              ? const Padding(
                                  padding: EdgeInsets.all(11),
                                  child: Icon(Icons.check_circle_rounded, color: AppColors.green))
                              : SmallButton(d == null ? 'Add' : 'Change', soft: d != null,
                                  onPressed: () => _add(context, e.key, e.value.$1))),
                ]);
              }),
        ],
      );

  Future<void> _takeBack(BuildContext context, String id, String name) async {
    if (await sure(context, 'Take your $name back?',
            'HR will not see it any more. You can add it again.', 'Take it back') &&
        context.mounted) {
      await send(context, done: '$name taken back', (s) => s.delete('/hr/onboarding/documents/$id'));
    }
  }

  Future<void> _add(BuildContext context, String kind, String name) async {
    final how = await pickOne(context, 'Add your $name', [
      const Choice('camera', 'Take a photo', 'Lay it flat, in good light',
          Icons.photo_camera_outlined),
      const Choice('gallery', 'Choose a photo', 'From this phone',
          Icons.photo_library_outlined),
      if (kind != 'photo') const Choice('pdf', 'Choose a PDF', 'From this phone',
          Icons.picture_as_pdf_outlined),
    ]);
    if (how == null || !context.mounted) return;
    final PaperFile? file;
    try {
      file = await SampleScope.of(context).choosePaper(how.value, name);
    } catch (e) {
      if (context.mounted) showNote(context, 'The file could not be opened.');
      return;
    }
    if (file == null || !context.mounted) return;
    final f = file;
    await send(context, done: '$name sent to HR', (s) async {
      final key = await s.sendFile('/hr/onboarding/presign-upload',
          {'docType': kind, 'contentType': f.type}, f.type, f.bytes);
      await s.post('/hr/onboarding/documents',
          {'docType': kind, 'objectKey': key, 'fileName': f.name});
    });
  }
}
