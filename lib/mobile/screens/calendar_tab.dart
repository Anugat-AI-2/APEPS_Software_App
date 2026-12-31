import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';
import 'task_pages.dart';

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
    final picked = model.eventsOn(SampleModel.inDays(_day));
    return CompactPage(
      title: 'Calendar',
      subtitle: 'Your next 7 days',
      onHelp: () => openHelp(context),
      footer: PrimaryButton('New meeting',
          icon: Icons.add_rounded,
          onPressed: () => open(context, MeetingPage(day: SampleModel.inDays(_day)))),
      children: [
        AppCard(
          padding: const EdgeInsets.all(5),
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
        GroupTitle(_name(_day)),
        if (picked.isEmpty)
          RowGroup(children: [
            CompactRow(
              leading: const IconTile(Icons.event_available_outlined,
                  tone: Tone.grey, size: 40),
              title: 'Nothing planned',
              text: model.role.visits
                  ? 'A good day to book a visit'
                  : 'New meetings will show up here',
              trailing: !model.role.visits ? null : SmallButton('Book', soft: true, onPressed: () async {
                final lead = await pickCustomer(context, 'Book visit');
                if (lead != null && context.mounted) showBookVisit(context, lead);
              })),
          ])
        else
          _list(picked),
        // The days after it, so the week can be read without tapping.
        for (var i = _day + 1; i < 7; i++)
          if (model.eventsOn(SampleModel.inDays(i)) case final events
              when events.isNotEmpty) ...[
            GroupTitle(_name(i)),
            _list(events),
          ],
      ],
    );
  }

  String _name(int i) => switch (i) {
        0 => 'Today',
        1 => 'Tomorrow',
        _ => longDate(SampleModel.inDays(i)),
      };

  Widget _list(List<DayEvent> events) =>
      RowGroup(indent: 66, children: [for (final e in events) EventRow(e)]);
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
