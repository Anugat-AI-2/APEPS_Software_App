import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../jobs.dart';
import '../guides.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'admin_console.dart';
import 'help_page.dart';

class HomeTourKeys {
  final attendance = GlobalKey();
  final today = GlobalKey();
  final needsYou = GlobalKey();
  final help = GlobalKey();
}

/// Opens the notifications, with how many are new.
class _Bell extends StatelessWidget {
  const _Bell(this.count);
  final int count;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: count == 0 ? 'Notifications' : 'Notifications, $count new',
        style: IconButton.styleFrom(
            minimumSize: const Size(44, 44)),
        onPressed: () => openPage(context, AppPage.notifications),
        icon: Badge(
            isLabelVisible: count > 0,
            label: Text(count > 99 ? '99+' : '$count'),
            backgroundColor: AppColors.red,
            child: const Icon(Icons.notifications_none_rounded, color: AppColors.black)),
      );
}

/// The whole day on one page: small rows in groups, so little is hidden
/// below the fold.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.keys});
  final HomeTourKeys keys;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final now = nowInIndia();
    final role = model.role;
    final needs = model.needsYou, work = model.openWork;
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: AppColors.canvas,
        // The page stops below the phone's own clock and battery.
        child: Padding(padding: EdgeInsets.only(top: pad.top), child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 10, 16, pad.bottom + 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const ViewAsStrip(),
            Row(children: [
              RoleAvatar(role, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(role.label, style: AppText.row),
                  Text(longDate(now), style: AppText.meta),
                ]),
              ),
              _Bell(model.unread),
              const SizedBox(width: 4),
              HelpPill(key: keys.help, onPressed: () => openHelp(context)),
            ]),
            const SizedBox(height: 12),
            Text('${greetingFor(now)}, ${model.person.split(' ').first}',
                style: AppText.pageTitle.copyWith(fontSize: 28)),
            Text(_say(model), style: AppText.meta.copyWith(fontSize: 14)),
            const SizedBox(height: 12),
            if (role == AppRole.admin) const AdminHome() else StatRow(model.stats),
            if (role.isMarked) ...[
              const SizedBox(height: 10),
              _Attendance(key: keys.attendance),
            ],
            if (role.visits) ...[
              const SizedBox(height: 12),
              const _Shortcuts(),
              ..._today(context, model),
            ],
            if (needs.isNotEmpty) ...[
              GroupTitle('Needs you',
                  count: needs.length,
                  action: 'All customers',
                  onAction: () => openPage(context, AppPage.sales)),
              RowGroup(
                key: keys.needsYou,
                indent: 66,
                children: [for (final l in needs) _NeedRow(l)]),
            ],
            // Every other role decides things first, then has its own day.
            if (!role.visits) ...[
              if (work.isNotEmpty) ...[
                GroupTitle('Needs you',
                    count: work.length,
                    action: 'See all',
                    onAction: () => openPage(context, work.first.page)),
                RowGroup(
                  key: keys.needsYou,
                  indent: 66,
                  children: [for (final w in model.topWork) WorkRow(w)]),
              ],
              ..._today(context, model),
              for (final f in model.facts) FactGroup(f),
            ],
            if (!model.guideCardHidden) ...[
              const SizedBox(height: 14),
              const _GuideRow(),
            ],
          ]),
        )),
      ),
    );
  }

  /// The day in one line, under the greeting.
  static String _say(SampleModel model) {
    final asks = model.role.visits ? model.needsYou.length : model.openWork.length;
    final tasks = model.openTasks;
    final parts = [
      if (asks > 0) model.role.visits
          ? '$asks ${asks == 1 ? 'customer' : 'customers'}'
          : '$asks ${asks == 1 ? 'decision' : 'decisions'}',
      if (tasks > 0) '$tasks ${tasks == 1 ? 'task' : 'tasks'}',
    ];
    return parts.isEmpty
        ? 'You are up to date'
        : '${parts.join(' and ')} ${asks + tasks == 1 ? 'needs' : 'need'} you today';
  }

  List<Widget> _today(BuildContext context, SampleModel model) => [
        GroupTitle('Today',
            action: 'Calendar',
            onAction: () => openPage(context, AppPage.calendar)),
        _Today(key: keys.today),
      ];
}

/// HR marks attendance, so this only shows it. The button asks for leave.
class _Attendance extends StatelessWidget {
  const _Attendance({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final mark = model.isLive
        ? model.markOn(0, '')
        : model.markOn(0, model.role.person) ?? DayMark.present;
    final present = mark == DayMark.present, left = model.leaveLeft;
    return RowGroup(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        child: Row(children: [
          Icon(
              mark == null
                  ? Icons.schedule_rounded
                  : present
                  ? Icons.check_circle_rounded
                  : Icons.beach_access_outlined,
              color: present ? AppColors.green : AppColors.blue, size: 22),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  mark == null
                      ? 'HR has not marked today yet'
                      : present ? 'HR marked you present' : 'HR marked: ${mark.label}',
                  style: AppText.row),
              Text(
                  model.leaveAsked[model.role] ??
                      (left == null
                          ? 'HR has not added your leave yet'
                          : '${left.toStringAsFixed(left % 1 == 0 ? 0 : 1)} leave days left'),
                  style: AppText.meta),
            ]),
          ),
          const SizedBox(width: 8),
          SmallButton('Apply leave',
              soft: true, onPressed: () => showApplyLeave(context)),
        ]),
      ),
    ]);
  }
}

/// The four things people do most. Each asks which customer, then does it.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _button(context, Icons.photo_camera_rounded, 'Log visit',
              (l) => LeadNeed.logVisit.run(context, l), main: true),
          _button(context, Icons.event_rounded, 'Book visit',
              (l) => showBookVisit(context, l)),
          _button(context, Icons.description_rounded, 'Quotation',
              (l) => l.need == LeadNeed.shareQuotation
                  ? showShareQuotation(context, l)
                  : showAskQuotation(context, l)),
          _button(context, Icons.call_rounded, 'Call',
              (l) => callPerson(context, l.contact, l.phone)),
        ],
      );

  Widget _button(BuildContext context, IconData icon, String label,
          ValueChanged<Lead> onPick, {bool main = false}) =>
      RoundAction(icon, label, main: main, onTap: () async {
        final lead = await pickCustomer(context, label);
        if (lead != null && context.mounted) onPick(lead);
      });
}

/// Visits, meetings and tasks in one list, in the order they happen.
class _Today extends StatelessWidget {
  const _Today({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final rows = <(int, Widget)>[
      for (final e in model.eventsOn(SampleModel.today))
        if (!e.done) (e.minutes, EventRow(e)),
      for (final t in model.tasks)
        if (t.group != TaskGroup.later) (t.minutes ?? 0, _task(context, model, t)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    // What is finished goes below what is still to do.
    final finished = [
      for (final e in model.eventsOn(SampleModel.today))
        if (e.done) EventRow(e),
    ];
    if (rows.isEmpty && finished.isEmpty) {
      return const RowGroup(children: [
        CompactRow(
            leading: IconTile(Icons.event_available_outlined, tone: Tone.grey, size: 40),
            title: 'Nothing planned today',
            text: 'New visits, meetings and tasks show up here'),
      ]);
    }
    return RowGroup(indent: 66, children: [for (final r in rows) r.$2, ...finished]);
  }

  Widget _task(BuildContext context, SampleModel model, TaskItem t) => CompactRow(
        leading: t.group == TaskGroup.late
            ? Text('Late',
                style: AppText.meta.copyWith(
                    color: AppColors.red, fontWeight: FontWeight.w700))
            : TimeLabel(t.minutes ?? -1),
        title: t.title,
        struck: t.done,
        text: [if (const ['Urgent', 'High'].contains(t.priority)) t.priority, t.from].join(', '),
        trailing: DoneCircle(task: t));
}

class _NeedRow extends StatelessWidget {
  const _NeedRow(this.lead);
  final Lead lead;
  @override
  Widget build(BuildContext context) => CompactRow(
        leading: Monogram(lead.customer, size: 36),
        title: lead.customer,
        text: lead.next,
        textColor: lead.need == LeadNeed.redoVisit ? AppColors.red : null,
        onTap: () => openCustomer(context, lead),
        trailing: SmallButton(lead.need.shortLabel,
            soft: true, onPressed: () => lead.need.run(context, lead)));
}

class _GuideRow extends StatelessWidget {
  const _GuideRow();
  @override
  Widget build(BuildContext context) => RowGroup(children: [
        CompactRow(
          leading: const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.marigold,
              child: AnugatStar(size: 22, color: AppColors.ink)),
          title: 'New to the app?',
          text: '${guidesFor(SampleScope.of(context).role).length} short guides',
          onTap: () => openHelp(context),
          trailing: IconButton(
            tooltip: 'Hide this',
            onPressed: SampleScope.of(context).hideGuideCard,
            icon: const Icon(Icons.close_rounded,
                size: 20, color: AppColors.inkMuted))),
      ]);
}
