import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../guides.dart';
import '../lead_widgets.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

class HomeTourKeys {
  final attendance = GlobalKey();
  final today = GlobalKey();
  final needsYou = GlobalKey();
  final help = GlobalKey();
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
    final needs = model.needsYou;
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: AppColors.canvas,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, pad.top + 10, 16, pad.bottom + 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const PersonAvatar(size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${greetingFor(now)}, ${SampleModel.firstName}',
                      style: AppText.section),
                  Text(longDate(now), style: AppText.meta),
                ]),
              ),
              TextButton.icon(
                key: keys.help,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  minimumSize: const Size(48, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () => openHelp(context),
                icon: const Icon(Icons.help_outline_rounded, size: 19),
                label: const Text('Help')),
            ]),
            const SizedBox(height: 14),
            _Attendance(key: keys.attendance),
            const SizedBox(height: 10),
            const _Numbers(),
            const SizedBox(height: 16),
            const _Shortcuts(),
            GroupTitle('Today',
                action: 'Calendar', onAction: () => model.openTab(3)),
            _Today(key: keys.today),
            if (needs.isNotEmpty) ...[
              GroupTitle('Needs you',
                  count: needs.length,
                  action: 'All customers',
                  onAction: () => model.openTab(1)),
              RowGroup(
                key: keys.needsYou,
                indent: 66,
                children: [for (final l in needs) _NeedRow(l)]),
            ],
            if (!model.guideCardHidden) ...[
              const SizedBox(height: 14),
              const _GuideRow(),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Attendance extends StatelessWidget {
  const _Attendance({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final at = model.checkedInAt;
    return RowGroup(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
        child: Row(children: [
          Icon(at == null ? Icons.wb_sunny_rounded : Icons.check_circle_rounded,
              color: at == null ? AppColors.amber : AppColors.green, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(at == null ? 'Have you reached work?' : 'You came in at $at',
                  style: AppText.row),
              Text(at == null ? 'Work starts at 9:30 am' : 'Raipur office',
                  style: AppText.meta),
            ]),
          ),
          if (at == null) SmallButton('I am here', onPressed: model.checkIn),
        ]),
      ),
    ]);
  }
}

/// Three numbers side by side, each with how far along it is.
class _Numbers extends StatelessWidget {
  const _Numbers();
  @override
  Widget build(BuildContext context) {
    final m = SampleScope.of(context);
    final finished = m.tasks.length - m.openTasks;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tile('Visits', m.visitsCounted, m.visitsTarget, AppColors.blue,
            m.visitsWaiting == 0 ? 'this month' : '${m.visitsWaiting} waiting',
            () => m.openTab(1)),
        const SizedBox(width: 10),
        _tile('Sold', m.machinesSold, m.machinesTarget, AppColors.green,
            'this month', () => m.openTab(1)),
        const SizedBox(width: 10),
        _tile('Tasks', finished, m.tasks.length, AppColors.amber,
            m.lateTasks > 0 ? '${m.lateTasks} late' : 'done',
            () => m.openTab(2), warn: m.lateTasks > 0),
      ]),
    );
  }

  Widget _tile(String name, int done, int of, Color color, String note,
          VoidCallback onTap, {bool warn = false}) =>
      Expanded(
        child: RowGroup(children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _fit(Text(name, style: AppText.meta)),
                _fit(Text.rich(TextSpan(
                    text: '$done',
                    style: AppText.pageTitle,
                    children: [TextSpan(text: ' / $of', style: AppText.meta)]))),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: LinearProgressIndicator(
                      value: done / of,
                      minHeight: 5,
                      color: color,
                      backgroundColor: AppColors.wash)),
                const SizedBox(height: 6),
                _fit(Text(note,
                    style: AppText.meta.copyWith(
                        fontSize: 12, color: warn ? AppColors.red : null))),
              ]),
            ),
          ),
        ]),
      );

  Widget _fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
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
              (l) => showShareQuotation(context, l)),
          _button(context, Icons.call_rounded, 'Call',
              (l) => showNote(context, 'In the finished app this calls ${l.contact}.')),
        ],
      );

  Widget _button(BuildContext context, IconData icon, String label,
          ValueChanged<Lead> onPick, {bool main = false}) =>
      Expanded(
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final lead = await pickCustomer(context, label);
              if (lead != null && context.mounted) onPick(lead);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: main ? AppColors.amber : AppColors.navy),
                  child: Icon(icon,
                      size: 22, color: main ? AppColors.ink : Colors.white)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      style: AppText.meta.copyWith(
                          color: AppColors.ink, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      );
}

/// Visits, meetings and tasks in one list, in the order they happen.
class _Today extends StatelessWidget {
  const _Today({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final rows = <(int, Widget)>[
      for (final e in model.eventsOn(SampleModel.today))
        (e.minutes, _event(context, e)),
      for (final t in model.tasks)
        if (t.group != TaskGroup.later) (t.minutes ?? 0, _task(context, model, t)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return RowGroup(indent: 66, children: [for (final r in rows) r.$2]);
  }

  Widget _event(BuildContext context, DayEvent e) {
    final lead = e.lead;
    return CompactRow(
      leading: _time(e.minutes),
      title: e.title,
      text: e.done ? 'Sent to your GM' : e.detail,
      onTap: lead == null ? null : () => openCustomer(context, lead),
      trailing: e.done
          ? const Padding(
              padding: EdgeInsets.all(9),
              child: Icon(Icons.check_circle_rounded,
                  size: 26, color: AppColors.green, semanticLabel: 'Done'))
          : lead?.need == LeadNeed.logVisit
              ? SmallButton('Log', onPressed: () => lead!.need.run(context, lead))
              : const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.groups_outlined,
                      size: 24, color: AppColors.inkMuted)));
  }

  Widget _task(BuildContext context, SampleModel model, TaskItem t) => CompactRow(
        leading: t.minutes == null
            ? Text('Late',
                style: AppText.meta.copyWith(
                    color: AppColors.red, fontWeight: FontWeight.w700))
            : _time(t.minutes!),
        title: t.title,
        struck: t.done,
        text: t.from,
        trailing: DoneCircle(task: t));

  Widget _time(int minutes) {
    final [clockText, half] = clock(minutes ~/ 60, minutes % 60).split(' ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(clockText, style: AppText.row),
      Text(half, style: AppText.meta),
    ]);
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow(this.lead);
  final Lead lead;
  @override
  Widget build(BuildContext context) => CompactRow(
        leading: Monogram(lead.customer, size: 40),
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
          leading: Image.asset('assets/mobile/pointing_clock.png',
              height: 44, excludeFromSemantics: true),
          title: 'New to the app?',
          text: '${guides.length} short guides',
          onTap: () => openHelp(context),
          trailing: IconButton(
            tooltip: 'Hide this',
            onPressed: SampleScope.of(context).hideGuideCard,
            icon: const Icon(Icons.close_rounded,
                size: 20, color: AppColors.inkMuted))),
      ]);
}
