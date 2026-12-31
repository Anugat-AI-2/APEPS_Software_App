import 'package:flutter/material.dart';

import 'blobs.dart';
import 'compact.dart';
import 'components.dart';
import 'dates.dart';
import 'job_widgets.dart';
import 'jobs.dart';
import 'kit.dart';
import 'lead_widgets.dart';
import 'pictures.dart';
import 'roles.dart';
import 'sample_data.dart';
import 'store.dart';
import 'screens/papers_page.dart';
import 'screens/payment_pages.dart';
import 'screens/quote_pages.dart';
import 'screens/visit_check_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the right place for a waiting thing: its own page, or a sheet with
/// the facts when it only needs a yes or a no.
Future<void> showWork(BuildContext context, WorkItem item) {
  final page = switch (item.job) {
    final Quote q => QuotePage.prepare(q, item: item),
    VisitProof() => VisitCheckPage(item),
    Deal() => DealPage(item),
    JoiningPapers() => PapersPage(item),
    _ => null,
  };
  if (item.job case GoTo(:final page)) {
    openPage(context, page);
    return Future.value();
  }
  return page == null
      ? _showSheet(context, item)
      : Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

Future<void> _showSheet(BuildContext context, WorkItem item) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(item.title, style: AppText.pageTitle),
          Text(item.text, style: AppText.body),
          const SizedBox(height: 14),
          for (final (name, value) in item.facts) FactRow(name, value),
          const SizedBox(height: 16),
          if (item.paper case final open?) ...[
            OutlinedButton.icon(
                onPressed: () async {
                  final wrong = await open();
                  if (wrong == null || !sheet.mounted) return;
                  // A note would be hidden behind the sheet.
                  await showDialog<void>(
                      context: sheet,
                      builder: (box) => AlertDialog(
                              content: Text(wrong, style: AppText.body),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.of(box).pop(),
                                    child: const Text('OK')),
                              ]));
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                label: const Text('Open the PDF')),
            const SizedBox(height: 8),
          ],
          for (final (i, choice) in item.choices.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            if (i == 0)
              PrimaryButton(choice.label,
                  icon: Icons.check_rounded,
                  onPressed: () => _settle(context, sheet, item, choice))
            else
              OutlinedButton(
                  onPressed: () => _settle(context, sheet, item, choice),
                  child: Text(choice.label)),
          ],
        ]),
      ),
    );

Future<void> _settle(BuildContext page, BuildContext sheet, WorkItem item,
    WorkChoice choice) async {
  final yes = choice == item.choices.first, model = SampleScope.of(sheet);
  var reason = '';
  if (!yes && item.whyNot.isNotEmpty) {
    final said = await askReason(sheet,
        title: 'Why not?',
        text: 'They will see this.',
        button: choice.label,
        reasons: item.whyNot);
    if (said == null || !sheet.mounted) return;
    reason = said;
  }
  Navigator.of(sheet).pop();
  final save = model.decide(item, yes, choice.result, reason);
  if (!page.mounted || !await saved(page, save) || !page.mounted) return;
  showNote(page, '${item.title}: ${choice.result.toLowerCase()}');
}

class WorkRow extends StatelessWidget {
  const WorkRow(this.item, {super.key});
  final WorkItem item;
  @override
  Widget build(BuildContext context) {
    final result = item.result;
    return CompactRow(
      leading: item.icon == null
          ? Monogram(item.title, size: 40)
          : IconTile(item.icon!, size: 40, tone: item.late ? Tone.red : Tone.grey),
      title: item.title,
      text: result ?? item.text,
      textColor: item.late && result == null ? AppColors.red : null,
      onTap: result == null ? () => showWork(context, item) : null,
      trailing: result != null
          ? const Padding(
              padding: EdgeInsets.all(5),
              child: Icon(Icons.check_circle_rounded, color: AppColors.green))
          : SmallButton(item.button,
              soft: true, onPressed: () => showWork(context, item)));
  }
}

/// A role's main list: what is waiting, by kind, then what is settled.
class WorkPage extends StatefulWidget {
  const WorkPage(this.page, {super.key, required this.onHelp});
  final AppPage page;
  final VoidCallback onHelp;
  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  String _query = '';
  bool _busy = false;

  /// A leave on a day with visits needs a look of its own.
  static bool _clear(WorkItem w) =>
      w.kind == 'Leave' && w.facts.every((f) => f.$1 != 'Careful');

  Future<void> _allLeave(List<WorkItem> leave) async {
    if (!await sure(context, 'Say yes to ${leave.length} leave requests?',
            '${leave.map((w) => w.title).toSet().join(', ')}. '
                'The days are taken off at once.', 'Yes to all') ||
        !mounted) {
      return;
    }
    final model = SampleScope.of(context);
    setState(() => _busy = true);
    var done = 0;
    String? wrong;
    for (final w in leave) {
      final said = await model.decide(w, true, w.choices.first.result);
      said == null ? done++ : wrong ??= '${w.title}: $said';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showNote(context, wrong == null ? '$done approved' : '$done approved. $wrong');
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context), page = widget.page;
    final items = model.workOn(page);
    final waiting = items.where((w) => w.result == null).toList();
    final open_ = [
      for (final w in waiting)
        if ('${w.title} ${w.text} ${w.facts.map((f) => f.$2).join(' ')}'
            .toLowerCase().contains(_query)) w,
    ];
    final done = items.where((w) => w.result != null).toList();
    final leave = waiting.where(_clear).toList();
    return CompactPage(
      title: page.label,
      subtitle: waiting.isEmpty ? 'Nothing is waiting' : '${waiting.length} waiting for you',
      onHelp: widget.onHelp,
      children: [
        if (waiting.isNotEmpty)
          HeroCard('Waiting for you', '${waiting.length}',
              icon: page.icon,
              part: share(done.length, items.length),
              facts: [
                (
                  '${waiting.where((w) => w.late).length}',
                  'late',
                ),
                ('${{for (final w in waiting) w.kind}.length}', 'kinds of work'),
                ('${done.length}', 'done today'),
              ]),
        if (waiting.isNotEmpty) const SizedBox(height: 10),
        if (waiting.length > 5 || _query.isNotEmpty) ...[
          SearchField(hint: 'Find a person or customer',
              onChanged: (q) => setState(() => _query = q)),
          const SizedBox(height: 10),
        ],
        if (waiting.isEmpty)
          const RowGroup(children: [
            CompactRow(
                leading: IconTile(Icons.check_rounded, tone: Tone.green, size: 40),
                title: 'All clear',
                text: 'New ones will show up here'),
          ])
        else if (open_.isEmpty)
          const Nothing('Nothing found', 'Try another name', icon: Icons.search_off_rounded),
        for (final kind in {for (final w in open_) w.kind}) ...[
          ..._group(kind, open_.where((w) => w.kind == kind).toList(), true),
          if (kind == 'Leave' && leave.length > 1 && _query.isEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: _busy ? null : () => _allLeave(leave),
                icon: const Icon(Icons.done_all_rounded, size: 20),
                label: Text(_busy
                    ? 'Saving...'
                    : leave.length == open_.where((w) => w.kind == kind).length
                        ? 'Yes to all ${leave.length}'
                        : 'Yes to the ${leave.length} without booked visits')),
          ],
        ],
        if (done.isNotEmpty) ..._group('Done today', done, false),
        if (page == AppPage.approvals && model.role == AppRole.hr) ...[
          const SizedBox(height: 14),
          RowGroup(children: [
            LinkRow(Icons.folder_shared_outlined, 'Papers checked before', 'Find one again and open it',
                onTap: () => open(context, const CheckedPapersPage())),
          ]),
        ],
      ],
    );
  }

  List<Widget> _group(String title, List<WorkItem> items, bool count) => [
        GroupTitle(title, count: count ? items.length : 0),
        RowGroup(indent: 66, children: [for (final w in items) WorkRow(w)]),
      ];
}

/// Numbers side by side, each with how far along it is.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key});
  final List<Stat> stats;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _hero(context, stats.first)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, s) in stats.skip(1).indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Expanded(child: _tile(context, s, i == 0 ? 1 : 3)),
              ],
            ]),
          ),
        ]),
      );

  /// The number that matters most, in the colour of the role.
  Widget _hero(BuildContext context, Stat s) => BlobCard(
        onTap: () => openPage(context, s.page),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Overline(s.name, color: Colors.white)),
            Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(s.page.icon, size: 16, color: AppColors.ink)),
          ]),
          const Spacer(),
          _fit(Text.rich(TextSpan(
              text: s.value,
              style: AppText.display.copyWith(color: Colors.white, fontSize: 36),
              children: [
                TextSpan(
                    text: _after(s), style: AppText.title.copyWith(color: Colors.white)),
              ]))),
          Text(s.note, style: AppText.meta.copyWith(color: Colors.white)),
          if (_hasGoal(s)) ...[
            const SizedBox(height: 9),
            _line(s, AppColors.marigold, Colors.white30),
          ],
        ]),
      );

  Widget _tile(BuildContext context, Stat s, int tone) {
    final ink = BlobCard.ink(tone);
    return BlobCard(
      tone: tone,
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
      onTap: () => openPage(context, s.page),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Overline(s.name, color: ink),
            _fit(Text.rich(TextSpan(
                text: s.value,
                style: AppText.pageTitle.copyWith(fontSize: 23, color: ink),
                children: [
                  TextSpan(
                      text: '${_after(s)}  ${s.note}',
                      style: AppText.meta.copyWith(letterSpacing: 0, color: ink)),
                ]))),
            if (_hasGoal(s)) ...[
              const SizedBox(height: 5),
              _line(s, ink, ink.withValues(alpha: .18)),
            ],
          ]),
    );
  }

  static String _after(Stat s) =>
      s.after.isEmpty || s.after.startsWith(' ') ? s.after : ' ${s.after}';

  /// A bar only means something next to a goal.
  bool _hasGoal(Stat s) => s.after.contains('/') || (s.part > 0 && s.part < 1);

  Widget _line(Stat s, Color color, Color track) => ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: LinearProgressIndicator(
          value: s.part.clamp(0, 1).toDouble(),
          minHeight: 5,
          color: color,
          backgroundColor: track));

  Widget _fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
}

/// People or places with one number each, to read and not to act on.
class FactGroup extends StatelessWidget {
  const FactGroup(this.group, {super.key});
  final Facts group;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GroupTitle(group.title),
        RowGroup(indent: 66, children: [
          for (final f in group.rows)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
              child: Row(children: [
                group.icon == null
                    ? Monogram(f.name, size: 36)
                    : IconTile(group.icon!, tone: Tone.grey, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Text(f.name, style: AppText.row)),
                      const SizedBox(width: 8),
                      Text(f.value, style: AppText.row),
                    ]),
                    Text(f.text,
                        style: AppText.meta
                            .copyWith(color: f.warn ? AppColors.red : null)),
                    if (f.part != null) ...[
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: LinearProgressIndicator(
                            value: f.part,
                            minHeight: 5,
                            color: AppColors.blue,
                            backgroundColor: AppColors.wash)),
                    ],
                  ]),
                ),
              ]),
            ),
        ]),
      ]);
}

/// Asks for leave. The person's manager gets it under Approvals.
Future<void> showApplyLeave(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _LeaveSheet());

class _LeaveSheet extends StatefulWidget {
  const _LeaveSheet();
  @override
  State<_LeaveSheet> createState() => _LeaveSheetState();
}

class _LeaveSheetState extends State<_LeaveSheet> {
  static const _kinds = ['Casual leave', 'Sick leave', 'Earned leave'];
  static const _reasons = ['Family work', 'Not well', 'Travel', 'Personal work'];
  int _kind = 0, _from = 1, _days = 1, _why = 0;

  @override
  Widget build(BuildContext context) {
    final days = _days == 1 ? '1 day' : '$_days days';
    Widget pick(String title, List<Widget> pills) => Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.title),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: pills),
          ]),
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Apply for leave', style: AppText.pageTitle),
        if (SampleScope.of(context).leaveLeft case final left?)
          Text('You have ${left.toStringAsFixed(left % 1 == 0 ? 0 : 1)} days left',
              style: AppText.body),
        pick('What kind?', [
          for (final (i, k) in _kinds.indexed)
            ChoicePill(k, selected: _kind == i, onTap: () => setState(() => _kind = i)),
        ]),
        pick('From which day?', [
          for (var i = 1; i <= 5; i++)
            ChoicePill(i == 1 ? 'Tomorrow' : shortDate(SampleModel.inDays(i)),
                selected: _from == i, onTap: () => setState(() => _from = i)),
        ]),
        pick('How many days?', [
          for (var i = 1; i <= 4; i++)
            ChoicePill('$i', selected: _days == i, onTap: () => setState(() => _days = i)),
        ]),
        pick('Why?', [
          for (final (i, r) in _reasons.indexed)
            ChoicePill(r, selected: _why == i, onTap: () => setState(() => _why = i)),
        ]),
        _Clash(SampleModel.inDays(_from), SampleModel.inDays(_from + _days - 1)),
        const SizedBox(height: 24),
        PrimaryButton('Ask for $days', icon: Icons.send_rounded, onPressed: () async {
          final page = Navigator.of(context).context;
          final save = SampleScope.of(context).askLeave(
              _kinds[_kind], SampleModel.inDays(_from), _days, _reasons[_why]);
          Navigator.of(context).pop();
          if (await saved(page, save) && page.mounted) {
            showNote(page, 'Leave request sent to your manager');
          }
        }),
      ]),
    );
  }
}

/// Work that is planned on the days somebody asks leave for. Only a hint: not
/// knowing never stops them.
class _Clash extends StatelessWidget {
  const _Clash(this.first, this.last);
  final DateTime first, last;
  @override
  Widget build(BuildContext context) => FutureBuilder(
      key: ValueKey((first, last)),
      future: _look(SampleScope.of(context).store),
      builder: (context, said) => said.data == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Notice(Icons.event_busy_outlined, said.data!, tone: Tone.amber)));

  Future<String?> _look(Store s) async {
    try {
      final d = await s.get('/hr/leave-requests/conflicts?startDate=${isoDay(first)}'
          '&endDate=${isoDay(last)}') as Json;
      final visits = numOf(d['visitCount']), tasks = numOf(d['taskCount']);
      if (visits + tasks == 0) return null;
      return 'You have ${[
        if (visits > 0) '$visits ${visits == 1 ? 'visit' : 'visits'}',
        if (tasks > 0) '$tasks ${tasks == 1 ? 'task' : 'tasks'}',
      ].join(' and ')} on these days. Your manager will see it.';
    } on ApiProblem {
      return null;
    }
  }
}

/// Lets the reviewer hold the phone as someone else. Samples only.
Future<void> showViewAs(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('View the app as', style: AppText.pageTitle),
              Text('Only for testing. Staff see just their own role.',
                  style: AppText.body),
            ])),
          for (final r in AppRole.values)
            CompactRow(
              leading: RoleAvatar(r, size: 40),
              title: r.label,
              text: r.about,
              onTap: () {
                Navigator.of(sheet).pop();
                SampleScope.of(context).viewAs(r);
              },
              trailing: SampleScope.of(sheet).role == r
                  ? const Icon(Icons.check_circle_rounded, color: AppColors.blue)
                  : null),
        ]),
      ),
    );

class RoleAvatar extends StatelessWidget {
  const RoleAvatar(this.role, {super.key, required this.size});
  final AppRole role;
  final double size;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final picture = role == model.role
        ? model.picture : !model.isLive && role == AppRole.salesManager ? 4 : null;
    return picture != null
        ? PersonAvatar(size: size, picture: picture)
        : ClipOval(
            child: Monogram(
                model.isLive ? role.label.replaceAll(RegExp('[^A-Za-z ]'), ' ') : role.person,
                size: size));
  }
}

/// The strip that shows whose app this is.
class ViewAsStrip extends StatelessWidget {
  const ViewAsStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    if (model.testRoom case final room?) return _TestStrip(room);
    return !model.canViewAs
      ? const SizedBox.shrink()
      : Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.amberSoft,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showViewAs(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
              child: Row(children: [
                Expanded(
                  child: Text(
                      '${SampleScope.of(context).isLive ? 'Test server' : 'Sample'}: '
                      '${SampleScope.of(context).role.label}',
                      style: AppText.meta.copyWith(color: AppColors.amberText))),
                const SizedBox(width: 8),
                Text('View as',
                    style: AppText.meta.copyWith(
                        color: AppColors.amberText, fontWeight: FontWeight.w700)),
                const Icon(Icons.unfold_more_rounded,
                    size: 18, color: AppColors.amberText),
              ]),
            ),
          ),
        ),
      );
  }
}

/// Only for the company's own test accounts: they see made-up data, and some
/// may look through another test account's eyes.
class _TestStrip extends StatelessWidget {
  const _TestStrip(this.room);
  final TestRoom room;

  Future<void> _switch(BuildContext context) async {
    final model = SampleScope.of(context);
    final List<Json> people;
    try {
      people = rowsOf(await model.store.get('/test-env/switch-targets'));
    } on ApiProblem catch (e) {
      if (context.mounted) showNote(context, e.text);
      return;
    }
    if (!context.mounted) return;
    final who = await pickOne(context, 'View the app as', [
      for (final p in people)
        if ('${p['id']}' != model.personId)
          Choice('${p['id']}', '${p['name']}',
              [textOf(p['roleLabel']), textOf(p['unitName'])].where((t) => t.isNotEmpty).join(', ')),
    ]);
    if (who == null) return;
    final wrong = await model.switchTo(who.value);
    if (wrong != null && context.mounted) showNote(context, wrong);
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    Widget action(String text, VoidCallback onTap) => TextButton(
        style: TextButton.styleFrom(
            foregroundColor: AppColors.amberText,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(44, 44)),
        onPressed: onTap,
        child: Text(text, style: AppText.meta.copyWith(
            color: AppColors.amberText, fontWeight: FontWeight.w700)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            // Goes to a second line when the letters are large.
            child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                runAlignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                      '${room.actingFor == null ? 'Test: made-up data' : 'Test: as ${model.person}'}'
                          '${room.version.isEmpty ? '' : ', ${room.version}'}',
                      style: AppText.meta.copyWith(color: AppColors.amberText)),
                  if (room.maySwitch || room.actingFor != null)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (room.actingFor != null) action('Back to me', () => model.backToMe()),
                      if (room.maySwitch) action('View as', () => _switch(context)),
                    ]),
                ]),
          ),
        ),
      ),
    );
  }
}
