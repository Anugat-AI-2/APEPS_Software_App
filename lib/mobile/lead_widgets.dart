import 'package:flutter/material.dart';

import 'app.dart';
import 'compact.dart';
import 'components.dart';
import 'dates.dart';
import 'job_widgets.dart';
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
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Monogram(lead.customer, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(lead.customer, style: AppText.row)),
                const SizedBox(width: 8),
                Text(lead.value, style: AppText.row),
              ]),
              Text('${lead.machine}, ${lead.place.split(',').first}',
                  style: AppText.meta),
              Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      _MiniSteps(lead.step),
                      const SizedBox(height: 5),
                      Text(lead.next,
                          style: AppText.meta.copyWith(
                              color: need == LeadNeed.redoVisit
                                  ? AppColors.red
                                  : AppColors.ink)),
                    ]),
                ),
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
        child: Row(children: [
          for (final s in LeadStep.values)
            Container(
              width: 24,
              height: 5,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: s.index < step.index
                    ? AppColors.navy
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
      {super.key, required this.selected, required this.onTap, this.opens = false});
  final String label;

  /// [opens] adds an arrow: it shows choices instead of being one.
  final bool selected, opens;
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
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: Text(label,
                          style: AppText.button.copyWith(
                              color: selected ? Colors.white : AppColors.ink))),
                    if (opens)
                      Icon(Icons.expand_more_rounded, size: 20,
                          color: selected ? Colors.white : AppColors.inkMuted),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// [move] is a visit that is booked already and goes to another day.
Future<void> showBookVisit(BuildContext context, Lead lead, {DayEvent? move}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BookVisitSheet(lead: lead, move: move),
    );

class _BookVisitSheet extends StatefulWidget {
  const _BookVisitSheet({required this.lead, this.move});
  final Lead lead;
  final DayEvent? move;
  @override
  State<_BookVisitSheet> createState() => _BookVisitSheetState();
}

class _BookVisitSheetState extends State<_BookVisitSheet> {
  static const _times = [10 * 60, 11 * 60 + 30, 14 * 60, 15 * 60 + 30, 17 * 60];
  late final _title = TextEditingController(text: widget.move?.note);
  final _agenda = TextEditingController(),
      _note = TextEditingController();
  DateTime _day = SampleModel.inDays(1);
  late int? _time = (widget.move?.minutes ?? -1) < 0 ? null : widget.move!.minutes;
  bool _more = false;

  @override
  void dispose() {
    for (final c in [_title, _agenda, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = _time;
    final when = time == null
        ? null
        : '${shortDate(_day)}, ${clock(time ~/ 60, time % 60)}';
    final soon = [for (var i = 1; i <= 5; i++) SampleModel.inDays(i)];
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.move == null ? 'Book a visit' : 'Move this visit', style: AppText.pageTitle),
          const SizedBox(height: 2),
          Text('${widget.lead.customer}, ${widget.lead.place}',
              style: AppText.body),
          if (widget.move case final old?)
            Text('Now: ${shortDate(old.day)}, ${old.time}', style: AppText.body),
          const SizedBox(height: 20),
          const Text('Which day?', style: AppText.title),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, d) in soon.indexed)
              ChoicePill(i == 0 ? 'Tomorrow' : shortDate(d),
                  selected: _day == d, onTap: () => setState(() => _day = d)),
            ChoicePill(soon.contains(_day) ? 'Another day' : shortDate(_day),
                opens: true, selected: !soon.contains(_day), onTap: () async {
              final d = await pickDay(context, now: _day);
              if (d != null && mounted) setState(() => _day = d);
            }),
          ]),
          const SizedBox(height: 20),
          const Text('What time?', style: AppText.title),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in _times)
              ChoicePill(clock(t ~/ 60, t % 60),
                  selected: _time == t, onTap: () => setState(() => _time = t)),
            ChoicePill(
                time == null || _times.contains(time)
                    ? 'Another time' : clock(time ~/ 60, time % 60),
                opens: true, selected: time != null && !_times.contains(time), onTap: () async {
              final t = await pickMinutes(context);
              if (t != null && mounted) setState(() => _time = t);
            }),
          ]),
          const SizedBox(height: 14),
          if (_more) ...[
            const SizedBox(height: 6),
            LabelField('What is the visit for?', _title, hint: 'Show the new mixer'),
            LabelField('What will you talk about?', _agenda, hint: 'Price and delivery'),
            LabelField('Note for the team', _note, lines: 2),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: () => setState(() => _more = true),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Add a title, plan or note')),
            ),
          const SizedBox(height: 10),
          PrimaryButton(
            when == null ? 'Choose a time' : '${widget.move == null ? 'Book' : 'Move to'} $when',
            icon: Icons.event_available_outlined,
            onPressed: time == null
                ? null
                : () async {
                    final page = Navigator.of(context).context;
                    final about = [
                      for (final c in [_title, _agenda, _note])
                        if (c.text.trim().isNotEmpty) c.text.trim(),
                    ].join('. ');
                    final model = SampleScope.of(context), old = widget.move;
                    final save = old == null
                        ? model.bookVisit(widget.lead, _day, time, about: about)
                        : model.moveVisit(widget.lead, old, _day, time, about: about);
                    Navigator.of(context).pop();
                    if (await saved(page, save) && page.mounted) {
                      showNote(page, 'Visit ${old == null ? 'booked for' : 'moved to'} $when');
                    }
                  },
          ),
        ],
      ),
    );
  }
}

/// The machines somebody may buy: tap one, then say how many and what they
/// would pay for it.
class Wishes {
  Wishes(Iterable<(String, int, int?)> start) {
    for (final (name, count, price) in start) {
      add(name, count, price);
    }
  }
  final counts = <String, int>{};
  final prices = <String, TextEditingController>{};

  void add(String name, [int count = 1, int? price]) {
    counts[name] = count;
    // What was typed stays when a machine is taken out and put back.
    prices[name] ??= TextEditingController(text: price == null ? '' : groupDigits('$price'));
  }

  void remove(String name) => counts.remove(name);

  /// By name: how many, and the price of one when it was written down.
  Map<String, (int, int?)> get all => {
        for (final e in counts.entries)
          e.key: (e.value, switch (moneyIn(prices[e.key]!)) { null || 0 => null, final n => n }),
      };

  /// "2 Drill rig at ₹30 lakh"
  static String say(String name, (int, int?) w) => [
        if (w.$1 > 1) '${w.$1}', name, if (w.$2 != null) 'at ${shortRupees(w.$2!)}',
      ].join(' ');

  void dispose() {
    for (final c in prices.values) {
      c.dispose();
    }
  }
}

class WishesField extends StatelessWidget {
  const WishesField(this.wishes, {super.key, required this.onChanged});
  final Wishes wishes;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context), w = wishes;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in {...model.machineNames, ...w.counts.keys})
          ChoicePill(m, selected: w.counts.containsKey(m), onTap: () {
            w.counts.containsKey(m) ? w.remove(m) : w.add(m);
            onChanged();
          }),
      ]),
      for (final m in w.counts.keys) ...[
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(m, style: AppText.row)),
              CountStep(w.counts[m]!, name: m, onChanged: (n) {
                n == 0 ? w.remove(m) : w.counts[m] = n;
                onChanged();
              }),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LabelField('Price they expect for one (optional)', w.prices[m]!,
                  money: true, onChanged: onChanged,
                  help: model.prices[m] == null
                      ? null : 'Our price is ${shortRupees(model.prices[m]!)}.'),
            ),
          ]),
        ),
      ],
    ]);
  }
}

/// Minus, a number, plus.
class CountStep extends StatelessWidget {
  const CountStep(this.count, {super.key, required this.name, required this.onChanged});
  final int count;
  final String name;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (count > 0) ...[
          IconButton(
              tooltip: 'One less $name',
              onPressed: () => onChanged(count - 1),
              icon: const Icon(Icons.remove_circle_outline_rounded)),
          Text('$count', style: AppText.section),
        ],
        IconButton(
            tooltip: 'Add $name',
            onPressed: () => onChanged(count + 1),
            icon: const Icon(Icons.add_circle_rounded, color: AppColors.navy)),
      ]);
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
        padding: const EdgeInsets.all(11), child: Icon(icon, size: 24, color: color));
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
