import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../store.dart';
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
  int _day = 0, _view = 0;
  DateTime _month = thisMonth;
  DateTime? _picked;

  /// A month at a time, for looking further ahead or back.
  List<Widget> _wholeMonth(SampleModel model) {
    final last = DateTime(_month.year, _month.month + 1, 0).day;
    final day = _picked ?? (_month == thisMonth ? SampleModel.today : _month);
    final events = model.eventsOn(day);
    return [
      MonthSwitch(_month, ahead: 12, onChanged: (m) => setState(() {
            _month = m;
            _picked = null;
          })),
      MonthCalendar(_month, marks: {
        for (var d = 1; d <= last; d++)
          if (model.eventsOn(DateTime(_month.year, _month.month, d)).length case final n when n > 0)
            d: (Tone.blue, '$n ${n == 1 ? 'plan' : 'plans'}'),
      }, onTap: (d) => setState(() => _picked = DateTime(_month.year, _month.month, d))),
      GroupTitle(longDate(day)),
      if (events.isEmpty)
        const Nothing('Nothing planned', 'Tap a coloured day to see its plans',
            icon: Icons.event_available_outlined)
      else
        _list(events),
    ];
  }


  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final picked = model.eventsOn(SampleModel.inDays(_day));
    return CompactPage(
      title: 'Calendar',
      subtitle: _view == 0 ? 'Your next 7 days' : 'A month at a time',
      onHelp: () => openHelp(context),
      footer: PrimaryButton('New meeting',
          icon: Icons.add_rounded,
          onPressed: () => open(context, MeetingPage(
              day: _view == 1 && _picked != null && !_picked!.isBefore(SampleModel.today)
                  ? _picked! : SampleModel.inDays(_day)))),
      children: [
        Segments(const [('Next 7 days', 0), ('Month', 0)],
            index: _view, onTap: (i) => setState(() => _view = i)),
        const SizedBox(height: 10),
        if (_view == 1) ..._wholeMonth(model) else ...[
        BlobCard(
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
        const GroupTitle('Your other calendar'),
        RowGroup(children: [
          LinkRow(Icons.event_repeat_rounded, 'Google Calendar', 'Tasks go there, its plans come here',
              onTap: () => open(context, const GoogleCalendarPage())),
        ]),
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

/// Connects somebody's own Google Calendar.
class GoogleCalendarPage extends StatelessWidget {
  const GoogleCalendarPage({super.key});
  @override
  Widget build(BuildContext context) => Loaded(
      page: 'Google Calendar',
      load: (s) async => await s.get('/calendar/accounts') as Json,
      builder: (context, data) {
        final mine = rowsOf(data['accounts']), can = data['available'] == true;
        Future<void> connect() async {
          Json? said;
          if (await send(context, (s) async =>
                  said = await s.post('/calendar/google/connect') as Json?) && context.mounted) {
            openLink(context, textOf(said?['authorizationUrl']));
          }
        }

        return JobPage(
          title: 'Google Calendar',
          actions: [
            if (can && mine.isEmpty)
              PrimaryButton('Connect my Google Calendar', icon: Icons.link_rounded, onPressed: connect),
          ],
          children: [
            const Notice(Icons.info_outline_rounded,
                'Your tasks show up in Google in a calendar of their own. The plans in your Google '
                'Calendar show up here, only for you.', tone: Tone.blue),
            if (!can)
              const Notice(Icons.power_off_outlined,
                  'Your company has not switched this on yet.', tone: Tone.amber),
            for (final a in mine) ...[
              RowGroup(indent: 66, children: [
                LinkRow(Icons.check_circle_outline_rounded, '${a['accountEmail']}',
                    a['status'] == 'connected' ? 'Connected' : 'Google asks you to sign in again',
                    tone: a['status'] == 'connected' ? Tone.green : Tone.amber,
                    onTap: a['status'] == 'connected' ? null : connect),
                LinkRow(Icons.link_off_rounded, 'Disconnect', 'Nothing in Google is deleted',
                    tone: Tone.red, onTap: () => send(context, done: 'Disconnected',
                        (s) => s.delete('/calendar/accounts/${a['id']}'))),
              ]),
              const SizedBox(height: 10),
              Loaded(
                  load: (s) async => rowsOf((await s.get('/calendar/events?from=${isoDay(SampleModel.today)}'
                      '&to=${isoDay(SampleModel.inDays(7))}') as Json)['events']),
                  builder: (context, plans) => plans.isEmpty
                      ? const Nothing('Nothing in the next 7 days', 'Plans from Google show up here')
                      : Parts([
                          const GroupTitle('From Google, next 7 days'),
                          RowGroup(indent: 66, children: [
                            for (final e in plans)
                              CompactRow(
                                  leading: const IconTile(Icons.event_rounded, size: 40),
                                  title: textOf(e['title']).isEmpty ? 'Busy' : '${e['title']}',
                                  text: e['allDay'] == true
                                      ? '${plainDate('${e['start']}'.substring(0, 10))}, all day'
                                      : momentText(e['start'])),
                          ]),
                        ])),
            ],
          ],
        );
      });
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
          color: selected ? Colors.white : Colors.transparent,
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
                          color: selected ? AppColors.inkSoft : Colors.white)),
                  const SizedBox(height: 2),
                  Text('${day.day}',
                      style: AppText.section.copyWith(
                          color: selected ? AppColors.ink : Colors.white)),
                  const SizedBox(height: 5),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: busy ? AppColors.marigold : Colors.transparent)),
                ]),
              ),
            ),
          ),
        ),
      );
}
