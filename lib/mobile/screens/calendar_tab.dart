import 'package:flutter/material.dart';

import '../components.dart';
import '../dates.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

/// Seven days across the top, one day below.
class CalendarTab extends StatefulWidget {
  const CalendarTab({super.key});
  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  int _day = 0;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final day = SampleModel.inDays(_day);
    final events = model.eventsOn(day);
    return TabPage(
      header: Column(children: [
        HeaderRow(
          title: 'Calendar',
          subtitle: 'Your next 7 days',
          onHelp: () => openHelp(context)),
        const SizedBox(height: 14),
      ]),
      children: [
        AppCard(
          padding: const EdgeInsets.all(6),
          child: Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayButton(
                  day: SampleModel.inDays(i),
                  selected: i == _day,
                  busy: model.eventsOn(SampleModel.inDays(i)).isNotEmpty,
                  onTap: () => setState(() => _day = i))),
          ]),
        ),
        SectionTitle(switch (_day) {
          0 => 'Today',
          1 => 'Tomorrow',
          _ => longDate(day),
        }),
        if (events.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const IconTile(Icons.event_available_outlined,
                  tone: Tone.grey, size: 56),
              const SizedBox(height: 12),
              const Text('Nothing planned', style: AppText.section),
              const SizedBox(height: 2),
              const Text('A good day to book a visit.', style: AppText.body),
              const SizedBox(height: 8),
              TextButton(
                  onPressed: () => model.openTab(1),
                  child: const Text('See customers')),
            ]),
          ),
        for (final (i, e) in events.indexed)
          _EventRow(e, last: i == events.length - 1),
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.selected,
    required this.busy,
    required this.onTap,
  });
  final DateTime day;
  final bool selected, busy;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${longDate(day)}${busy ? ', has plans' : ''}',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? AppColors.navy : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(children: [
                  Text(shortDay(day),
                      style: AppText.meta.copyWith(
                          color: selected ? const Color(0xFFC7D3E0) : null)),
                  const SizedBox(height: 2),
                  Text('${day.day}',
                      style: AppText.section.copyWith(
                          color: selected ? Colors.white : null)),
                  const SizedBox(height: 5),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: busy ? AppColors.amber : Colors.transparent)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// The time on a line down the left, the event as a coloured block.
class _EventRow extends StatelessWidget {
  const _EventRow(this.event, {required this.last});
  final DayEvent event;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final lead = event.lead;
    final tone = event.done
        ? Tone.green
        : lead != null
            ? Tone.amber
            : Tone.blue;
    final (hour, half) = switch (event.time.split(' ')) {
      [final h, final a] => (h, a),
      _ => (event.time, ''),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 54,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            FittedBox(child: Text(hour, style: AppText.title)),
            Text(half, style: AppText.meta),
          ]),
        ),
        SizedBox(
          width: 26,
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned(
                top: 16,
                bottom: last ? 16 : -16,
                child: Container(width: 2, color: const Color(0xFFCBD3DE))),
            Positioned(
              top: 14,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.fg,
                  border: Border.all(color: Colors.white, width: 3)))),
          ]),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AppCard(
              color: tone.bg,
              onTap: lead == null ? null : () => openCustomer(context, lead),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(event.title, style: AppText.section),
                          const SizedBox(height: 2),
                          Text(event.detail,
                              style: AppText.body.copyWith(color: tone.fg)),
                        ]),
                    ),
                    if (lead != null)
                      Monogram(lead.customer, size: 42)
                    else
                      Icon(Icons.groups_rounded, size: 30, color: tone.fg),
                  ]),
                  if (event.done) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Icon(Icons.check_circle_rounded, size: 18, color: tone.fg),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Sent to your GM',
                            style: AppText.meta.copyWith(
                                color: tone.fg, fontWeight: FontWeight.w700))),
                    ]),
                  ],
                  if (lead?.need == LeadNeed.logVisit) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                        onPressed: () => lead.need.run(context, lead),
                        icon: Icon(lead!.need.icon, size: 20),
                        label: Text(lead.need.label)),
                  ],
                ]),
            ),
          ),
        ),
      ]),
    );
  }
}
