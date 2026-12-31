import 'package:flutter/material.dart';

import 'compact.dart';
import 'components.dart';
import 'dates.dart';
import 'jobs.dart';
import 'lead_widgets.dart';
import 'pictures.dart';
import 'roles.dart';
import 'sample_data.dart';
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

void _settle(
    BuildContext page, BuildContext sheet, WorkItem item, WorkChoice choice) {
  SampleScope.of(sheet)
      .decide(item, choice == item.choices.first, choice.result);
  Navigator.of(sheet).pop();
  if (page.mounted) showNote(page, '${item.title}: ${choice.result.toLowerCase()}');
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
          : IconTile(item.icon!, size: 40, tone: item.late ? Tone.red : Tone.blue),
      title: item.title,
      text: result ?? item.text,
      textColor: item.late && result == null ? AppColors.red : null,
      onTap: result == null ? () => showWork(context, item) : null,
      trailing: result != null
          ? const Padding(
              padding: EdgeInsets.all(11),
              child: Icon(Icons.check_circle_rounded, color: AppColors.green))
          : SmallButton(item.button,
              soft: true, onPressed: () => showWork(context, item)));
  }
}

/// A role's main list: what is waiting, by kind, then what is settled.
class WorkPage extends StatelessWidget {
  const WorkPage(this.page, {super.key, required this.onHelp});
  final AppPage page;
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) {
    final items = SampleScope.of(context).workOn(page);
    final open = items.where((w) => w.result == null).toList();
    final done = items.where((w) => w.result != null).toList();
    return CompactPage(
      title: page.label,
      subtitle: open.isEmpty ? 'Nothing is waiting' : '${open.length} waiting for you',
      onHelp: onHelp,
      children: [
        if (open.isEmpty)
          const RowGroup(children: [
            CompactRow(
                leading: IconTile(Icons.check_rounded, tone: Tone.green, size: 40),
                title: 'All clear',
                text: 'New ones will show up here'),
          ]),
        for (final kind in {for (final w in open) w.kind})
          ..._group(kind, open.where((w) => w.kind == kind).toList(), true),
        if (done.isNotEmpty) ..._group('Done today', done, false),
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
          for (final (i, s) in stats.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: _tile(context, s)),
          ],
        ]),
      );

  Widget _tile(BuildContext context, Stat s) => RowGroup(children: [
        InkWell(
          onTap: () => openPage(context, s.page),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _fit(Text(s.name, style: AppText.meta)),
              _fit(Text.rich(TextSpan(
                  text: s.value,
                  style: AppText.pageTitle,
                  children: [TextSpan(text: s.after, style: AppText.meta)]))),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(
                    value: s.part.clamp(0, 1).toDouble(),
                    minHeight: 5,
                    color: s.color,
                    backgroundColor: AppColors.wash)),
              const SizedBox(height: 6),
              _fit(Text(s.note,
                  style: AppText.meta.copyWith(
                      fontSize: 12, color: s.warn ? AppColors.red : null))),
            ]),
          ),
        ),
      ]);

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
                    ? Monogram(f.name, size: 40)
                    : IconTile(group.icon!, size: 40),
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
  int _kind = 0, _from = 1, _days = 1;

  @override
  Widget build(BuildContext context) {
    final from = shortDate(SampleModel.inDays(_from));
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
        const Text('You have ${SampleModel.leaveLeft} days left', style: AppText.body),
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
        const SizedBox(height: 24),
        PrimaryButton('Ask for $days', icon: Icons.send_rounded, onPressed: () {
          final page = Navigator.of(context).context;
          SampleScope.of(context).askLeave(_kinds[_kind], from, days);
          Navigator.of(context).pop();
          showNote(page, 'Leave request sent to your manager');
        }),
      ]),
    );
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
              Text('Only in these samples. Staff see just their own role.',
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
  Widget build(BuildContext context) => role == AppRole.salesManager
      ? PersonAvatar(size: size)
      : ClipOval(child: Monogram(role.person, size: size));
}

/// The strip that shows whose app this is.
class ViewAsStrip extends StatelessWidget {
  const ViewAsStrip({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.amberSoft,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showViewAs(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
              child: Row(children: [
                Expanded(
                  child: Text('Sample: ${SampleScope.of(context).role.label}',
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
