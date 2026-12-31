import 'package:flutter/material.dart';

import 'app.dart';
import 'compact.dart';
import 'components.dart';
import 'dates.dart';
import 'jobs.dart';
import 'kit.dart';
import 'roles.dart';
import 'sample_data.dart';
import 'screens/customer_page.dart';
import 'screens/deal_pages.dart';
import 'screens/task_pages.dart';
import 'screens/log_visit_page.dart';
import 'screens/quote_pages.dart';
import 'theme.dart';
import 'widgets.dart';

void openCustomer(BuildContext context, Lead lead) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => CustomerPage(lead: lead)));

/// Goes to a page: its tab if this role has one, else on top with Back.
void openPage(BuildContext context, AppPage page) {
  final model = SampleScope.of(context);
  final tab = model.role.bar.indexOf(page);
  if (tab >= 0) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    return model.openTab(tab);
  }
  Navigator.of(context).push(MaterialPageRoute(
      builder: (context) =>
          Scaffold(body: PageBackground(child: samplePage(context, page)))));
}

/// The one button a lead needs, worded the same everywhere it appears.
extension LeadNeedAction on LeadNeed {
  String get label => switch (this) {
        LeadNeed.bookVisit => 'Book visit',
        LeadNeed.redoVisit => 'Do visit again',
        LeadNeed.askQuotation => 'Ask for quotation',
        LeadNeed.shareQuotation => 'Share quotation',
        LeadNeed.logVisit => 'Log visit',
        LeadNeed.finalPrice => 'Agree final price',
        LeadNeed.handOver => 'Hand to Finance',
        LeadNeed.bankOrder => 'Add bank\'s order',
        LeadNeed.nothing => '',
      };
  /// For small buttons that sit next to the reason.
  String get shortLabel => switch (this) {
        LeadNeed.bookVisit => 'Book',
        LeadNeed.redoVisit => 'Redo',
        LeadNeed.askQuotation => 'Ask',
        LeadNeed.shareQuotation => 'Share',
        LeadNeed.logVisit => 'Log',
        LeadNeed.finalPrice => 'Agree',
        LeadNeed.handOver => 'Hand over',
        LeadNeed.bankOrder => 'Add',
        LeadNeed.nothing => '',
      };
  IconData get icon => switch (this) {
        LeadNeed.bookVisit => Icons.event_outlined,
        LeadNeed.redoVisit => Icons.replay_rounded,
        LeadNeed.askQuotation => Icons.request_quote_outlined,
        LeadNeed.shareQuotation => Icons.share_outlined,
        LeadNeed.logVisit => Icons.photo_camera_outlined,
        LeadNeed.finalPrice => Icons.handshake_outlined,
        LeadNeed.handOver => Icons.send_outlined,
        LeadNeed.bankOrder => Icons.upload_file_outlined,
        LeadNeed.nothing => Icons.hourglass_empty_rounded,
      };

  void run(BuildContext context, Lead lead) {
    switch (this) {
      case LeadNeed.bookVisit:
        showBookVisit(context, lead);
      case LeadNeed.askQuotation:
        showAskQuotation(context, lead);
      case LeadNeed.shareQuotation:
        showShareQuotation(context, lead);
      case LeadNeed.logVisit || LeadNeed.redoVisit:
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => LogVisitPage(lead: lead)));
      case LeadNeed.finalPrice:
        showFinalPrice(context, lead);
      case LeadNeed.handOver:
        open(context, HandOverPage(lead));
      case LeadNeed.bankOrder:
        open(context, BankOrderPage(lead));
      case LeadNeed.nothing:
        break;
    }
  }
}

/// The four selling stages: how far this customer has come.
class StepTrack extends StatelessWidget {
  const StepTrack(this.step, {super.key});
  final LeadStep step;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Step ${step.index + 1} of ${LeadStep.values.length}: ${step.label}',
        excludeSemantics: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final s in LeadStep.values) Expanded(child: _node(s)),
        ]),
      );

  Widget _node(LeadStep s) {
    final done = s.index < step.index, now = s == step;
    Widget line(bool show, bool filled) => Expanded(
        child: Container(
            height: 4,
            color: !show
                ? Colors.transparent
                : filled
                    ? AppColors.black
                    : AppColors.line));
    return Column(children: [
      Row(children: [
        line(s.index > 0, done || now),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? AppColors.black
                : now
                    ? AppColors.amber
                    : Colors.white,
            border: done || now
                ? null
                : Border.all(color: const Color(0xFFCBD3DE), width: 2)),
          child: done
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : now
                  ? const Icon(Icons.circle, size: 9, color: AppColors.ink)
                  : null),
        line(s != LeadStep.values.last, done),
      ]),
      const SizedBox(height: 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(s.label,
            style: AppText.meta.copyWith(
                color: now ? AppColors.ink : AppColors.inkMuted,
                fontWeight: now ? FontWeight.w700 : FontWeight.w500))),
    ]);
  }
}

/// One customer in a list: who, how far along, and the one thing to do.
class LeadRow extends StatelessWidget {
  const LeadRow(this.lead, {super.key});
  final Lead lead;
  @override
  Widget build(BuildContext context) {
    // Others can follow a lead, but only its own person acts on it.
    final need = SampleScope.of(context).role.visits ? lead.need : LeadNeed.nothing;
    return InkWell(
      onTap: () => openCustomer(context, lead),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 12, 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Monogram(lead.customer, size: 36),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(lead.customer, style: AppText.row)),
                const SizedBox(width: 8),
                Text(lead.value, style: AppText.row.copyWith(fontWeight: FontWeight.w800)),
              ]),
              Text(
                  [lead.machine, lead.place.split(',').first, lead.contact]
                      .where((x) => x.isNotEmpty).join(' · '),
                  style: AppText.meta),
              if (need == LeadNeed.nothing) const SizedBox(height: 4),
              Row(children: [
                _MiniSteps(lead.step),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(lead.next,
                      style: AppText.meta.copyWith(
                          fontWeight: FontWeight.w600,
                          color: need == LeadNeed.redoVisit
                              ? AppColors.red
                              : AppColors.ink))),
                if (need != LeadNeed.nothing) ...[
                  const SizedBox(width: 10),
                  SmallButton(need.shortLabel,
                      soft: need != LeadNeed.logVisit,
                      onPressed: () => need.run(context, lead)),
                ],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _MiniSteps extends StatelessWidget {
  const _MiniSteps(this.step);
  final LeadStep step;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Step ${step.index + 1} of ${LeadStep.values.length}: ${step.label}',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final s in LeadStep.values)
            Container(
              width: 10,
              height: 4,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: s.index < step.index
                    ? AppColors.black
                    : s == step
                        ? AppColors.amber
                        : AppColors.line,
                borderRadius: BorderRadius.circular(9))),
        ]),
      );
}

/// A tappable choice that is clearly on or off.
class ChoicePill extends StatelessWidget {
  const ChoicePill(this.label,
      {super.key, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.black : Colors.white,
          shape: StadiumBorder(
              side: BorderSide(
                  color: selected ? AppColors.black : AppColors.line,
                  width: 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(label,
                      style: AppText.button.copyWith(
                          fontSize: 12.5,
                          color: selected ? Colors.white : AppColors.ink)),
                ),
              ),
            ),
          ),
        ),
      );
}

Future<void> showBookVisit(BuildContext context, Lead lead) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BookVisitSheet(lead: lead),
    );

class _BookVisitSheet extends StatefulWidget {
  const _BookVisitSheet({required this.lead});
  final Lead lead;
  @override
  State<_BookVisitSheet> createState() => _BookVisitSheetState();
}

class _BookVisitSheetState extends State<_BookVisitSheet> {
  static const _times = [10 * 60, 11 * 60 + 30, 14 * 60, 15 * 60 + 30, 17 * 60];
  int _day = 1;
  int? _time;

  @override
  Widget build(BuildContext context) {
    final time = _time;
    final day = SampleModel.inDays(_day);
    final when = time == null
        ? null
        : '${shortDate(day)}, ${clock(time ~/ 60, time % 60)}';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Book a visit', style: AppText.pageTitle),
          const SizedBox(height: 2),
          Text('${widget.lead.customer}, ${widget.lead.place}',
              style: AppText.body),
          const SizedBox(height: 20),
          const Text('Which day?', style: AppText.title),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 1; i <= 5; i++)
              ChoicePill(i == 1 ? 'Tomorrow' : shortDate(SampleModel.inDays(i)),
                  selected: _day == i, onTap: () => setState(() => _day = i)),
          ]),
          const SizedBox(height: 20),
          const Text('What time?', style: AppText.title),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in _times)
              ChoicePill(clock(t ~/ 60, t % 60),
                  selected: _time == t, onTap: () => setState(() => _time = t)),
          ]),
          const SizedBox(height: 24),
          PrimaryButton(
            when == null ? 'Choose a time' : 'Book $when',
            icon: Icons.event_available_outlined,
            onPressed: time == null
                ? null
                : () async {
                    final page = Navigator.of(context).context;
                    final save =
                        SampleScope.of(context).bookVisit(widget.lead, day, time);
                    Navigator.of(context).pop();
                    if (await saved(page, save) && page.mounted) {
                      showNote(page, 'Visit booked for $when');
                    }
                  },
          ),
        ],
      ),
    );
  }
}

/// Asks the quotation desk to prepare one. Most of it is filled in already.
/// Starts the quotation form, filled in from what we know about the lead.
Future<void> showAskQuotation(BuildContext context, Lead lead) {
  final gstin = lead.gstin;
  return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuotePage.ask(
          Quote(
            customer: lead.customer,
            askedBy: SampleScope.of(context).person,
            asked: 'today',
            site: lead.place,
            gstin: gstin ?? sampleGstin,
            // The PAN is inside the GST number.
            pan: gstin == null || gstin.length != 15
                ? samplePan
                : gstin.substring(2, 12),
            lines: lead.wants),
          lead: lead)));
}

Future<void> showShareQuotation(BuildContext context, Lead lead) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Check before you send', style: AppText.pageTitle),
            const SizedBox(height: 14),
            FactRow('Customer', lead.customer),
            FactRow('Goes to', lead.contact),
            FactRow('Machine', lead.machine),
            FactRow('Price', lead.value),
            if (SampleScope.of(sheet).quoteOf(lead) case final q?)
              FactRow('With tax', rupees(q.total)),
            const SizedBox(height: 18),
            PrimaryButton(
              SampleScope.of(sheet).isLive ? 'Mark as shared' : 'Share on WhatsApp',
              icon: Icons.share_outlined,
              onPressed: () async {
                final save = SampleScope.of(sheet).quotationShared(lead);
                Navigator.of(sheet).pop();
                if (await saved(context, save) && context.mounted) {
                  showNote(context, 'Quotation shared with ${lead.contact}');
                }
              },
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(sheet).pop(),
              child: const Text('Something is wrong, do not send'),
            ),
          ],
        ),
      ),
    );

/// "Machine   1 excavator" on one line, wrapping when the text is large.
class FactRow extends StatelessWidget {
  const FactRow(this.name, this.value, {super.key});
  final String name, value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(name, style: AppText.body)),
          Expanded(flex: 4, child: Text(value, style: AppText.title)),
        ]),
      );
}

/// "11:00" over "am".
class TimeLabel extends StatelessWidget {
  const TimeLabel(this.minutes, {super.key});
  final int minutes;
  @override
  Widget build(BuildContext context) {
    final [hour, half] = minutes < 0
        ? ['Any', 'time']
        : clock(minutes ~/ 60, minutes % 60).split(' ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(hour, style: AppText.row),
      Text(half, style: AppText.meta),
    ]);
  }
}

/// A visit or meeting, the same on Home and in the Calendar.
class EventRow extends StatelessWidget {
  const EventRow(this.event, {super.key});
  final DayEvent event;
  @override
  Widget build(BuildContext context) {
    final lead = event.lead;
    Widget mark(IconData icon, Color color) => Padding(
        padding: const EdgeInsets.all(5), child: Icon(icon, size: 22, color: color));
    return CompactRow(
      leading: TimeLabel(event.minutes),
      title: event.title,
      text: event.done ? event.outcome : event.detail,
      onTap: lead != null
          ? () => openCustomer(context, lead)
          : event.meeting == null
              ? null
              : () => open(context, MeetingPage(meeting: event.meeting)),
      trailing: event.done
          ? mark(Icons.check_circle_rounded, AppColors.green)
          : lead == null
              ? mark(Icons.groups_outlined, AppColors.inkMuted)
              : lead.need == LeadNeed.logVisit
                  ? SmallButton('Log', onPressed: () => lead.need.run(context, lead))
                  : mark(Icons.chevron_right_rounded, AppColors.inkMuted));
  }
}
