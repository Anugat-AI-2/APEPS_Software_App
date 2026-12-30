import 'package:flutter/material.dart';

import 'components.dart';
import 'dates.dart';
import 'sample_data.dart';
import 'screens/customer_page.dart';
import 'screens/log_visit_page.dart';
import 'theme.dart';
import 'widgets.dart';

void openCustomer(BuildContext context, Lead lead) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => CustomerPage(lead: lead)));

/// The one button a lead needs, worded the same everywhere it appears.
extension LeadNeedAction on LeadNeed {
  String get label => switch (this) {
        LeadNeed.bookVisit => 'Book visit',
        LeadNeed.redoVisit => 'Do visit again',
        LeadNeed.shareQuotation => 'Share quotation',
        LeadNeed.logVisit => 'Log visit',
        LeadNeed.nothing => '',
      };
  /// For small buttons that sit next to the reason.
  String get shortLabel => switch (this) {
        LeadNeed.bookVisit => 'Book',
        LeadNeed.redoVisit => 'Redo',
        LeadNeed.shareQuotation => 'Share',
        LeadNeed.logVisit => 'Log',
        LeadNeed.nothing => '',
      };
  IconData get icon => switch (this) {
        LeadNeed.bookVisit => Icons.event_outlined,
        LeadNeed.redoVisit => Icons.replay_rounded,
        LeadNeed.shareQuotation => Icons.share_outlined,
        LeadNeed.logVisit => Icons.photo_camera_outlined,
        LeadNeed.nothing => Icons.hourglass_empty_rounded,
      };
  Tone get tone => switch (this) {
        LeadNeed.redoVisit => Tone.red,
        LeadNeed.bookVisit => Tone.amber,
        LeadNeed.shareQuotation || LeadNeed.logVisit => Tone.blue,
        LeadNeed.nothing => Tone.grey,
      };

  void run(BuildContext context, Lead lead) {
    switch (this) {
      case LeadNeed.bookVisit:
        showBookVisit(context, lead);
      case LeadNeed.shareQuotation:
        showShareQuotation(context, lead);
      case LeadNeed.logVisit || LeadNeed.redoVisit:
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => LogVisitPage(lead: lead)));
      case LeadNeed.nothing:
        break;
    }
  }
}

/// Visit, Quotation, Payment, Sold: how far this customer has come.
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
                    ? AppColors.navy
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
                ? AppColors.navy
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

/// A customer that needs one thing: who it is on top, what to do below.
class NeedCard extends StatelessWidget {
  const NeedCard(this.lead, {super.key, this.showSteps = false});
  final Lead lead;
  final bool showSteps;
  @override
  Widget build(BuildContext context) {
    final need = lead.need, tone = need.tone;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        onTap: () => openCustomer(context, lead),
        padding: const EdgeInsets.all(6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
            child: Row(children: [
              Monogram(lead.customer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lead.customer, style: AppText.section),
                    Text(lead.machine, style: AppText.meta),
                  ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(lead.value, style: AppText.section),
                Text(lead.place.split(',').first, style: AppText.meta),
              ]),
            ]),
          ),
          if (showSteps)
            Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: StepTrack(lead.step)),
          Container(
            padding: EdgeInsets.fromLTRB(14, 10, need == LeadNeed.nothing ? 14 : 8, 10),
            decoration: BoxDecoration(
                color: tone.bg, borderRadius: BorderRadius.circular(16)),
            child: need == LeadNeed.nothing
                ? _reason(tone)
                : Row(children: [
                    Expanded(child: _reason(tone)),
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .42),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16)),
                        onPressed: () => need.run(context, lead),
                        child: Text(need.label, textAlign: TextAlign.center))),
                  ]),
          ),
        ]),
      ),
    );
  }

  Widget _reason(Tone tone) => Row(children: [
        Icon(lead.need.icon, size: 20, color: tone.fg),
        const SizedBox(width: 9),
        Expanded(
          child: Text(lead.next,
              style: AppText.meta.copyWith(
                  color: tone.fg, fontWeight: FontWeight.w600))),
      ]);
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
          color: selected ? AppColors.navy : Colors.white,
          shape: StadiumBorder(
              side: BorderSide(
                  color: selected ? AppColors.navy : AppColors.line,
                  width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(label,
                      style: AppText.button.copyWith(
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
                : () {
                    final messenger = Navigator.of(context).context;
                    SampleScope.of(context).bookVisit(widget.lead, day, time);
                    Navigator.of(context).pop();
                    showNote(messenger, 'Visit booked for $when');
                  },
          ),
        ],
      ),
    );
  }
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
            const SizedBox(height: 18),
            PrimaryButton(
              'Share on WhatsApp',
              icon: Icons.share_outlined,
              onPressed: () {
                SampleScope.of(sheet).quotationShared(lead);
                Navigator.of(sheet).pop();
                showNote(context, 'Quotation shared with ${lead.contact}');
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
