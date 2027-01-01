import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'deal_pages.dart';
import 'help_page.dart';
import 'lead_form_page.dart';
import 'log_visit_page.dart';

/// One customer: what to do next at the top, who to call, then the details.
class CustomerPage extends StatelessWidget {
  const CustomerPage({super.key, required Lead lead}) : _lead = lead;
  final Lead _lead;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final mine = model.role.visits, lead = model.leadNow(_lead);
    final visits = model.events.where((e) => e.lead == lead).toList();
    final unfinished = lead.step != LeadStep.won && !lead.lost;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        actions: [
          HelpPill(onPressed: () => openHelp(context)),
          const SizedBox(width: 16),
        ],
      ),
      body: PageBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            Row(children: [
              const SizedBox(width: 4),
              Monogram(lead.customer, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(lead.customer, style: AppText.pageTitle),
                  Text('${lead.machine}, ${lead.value}', style: AppText.body),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                StepTrack(lead.step),
                const SizedBox(height: 12),
                const Text('What happens next', style: AppText.meta),
                Text(lead.next, style: AppText.title),
                if (mine && lead.need != LeadNeed.nothing) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.amber,
                        foregroundColor: AppColors.ink),
                    onPressed: () => lead.need.run(context, lead),
                    icon: Icon(lead.need.icon, size: 20),
                    label: Text(lead.need.label)),
                ] else if (!mine && unfinished &&
                    lead.step.index < LeadStep.finance.index && visits.every((v) => v.done)) ...[
                  const SizedBox(height: 12),
                  _AskOwner(lead),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RoundAction(Icons.call_rounded, 'Call',
                  onTap: () => callPerson(context, lead.contact, lead.phone)),
              RoundAction(Icons.chat_rounded, 'WhatsApp',
                  onTap: () => messagePerson(context, lead.contact, lead.phone)),
              RoundAction(Icons.directions_rounded, 'Directions',
                  onTap: () => showTheWay(context, lead.mapPlace)),
              if (mine && !lead.lost) RoundAction(Icons.event_rounded, 'Book visit',
                  onTap: () => showBookVisit(context, lead)),
            ]),
            if (visits.isNotEmpty) ...[
              const GroupTitle('Visits'),
              RowGroup(indent: 66, children: [
                for (final v in visits)
                  CompactRow(
                    leading: IconTile(
                        v.done ? Icons.check_rounded : Icons.place_outlined,
                        tone: v.done ? Tone.green : Tone.amber,
                        size: 40),
                    title: '${shortDate(v.day)}, ${v.time}',
                    text: v.done ? v.outcome : v.note.isEmpty ? 'Booked' : 'Booked. ${v.note}',
                    trailing: v.report != null && mine
                        ? TextButton(
                            onPressed: () => open(context, VisitReportPage(lead, v.report!)),
                            child: const Text('Correct'))
                        : v.done || !mine || lead.bookedVisit == null
                        ? null
                        : TextButton(
                            onPressed: () => changeVisit(context, lead, v),
                            child: const Text('Change'))),
              ]),
            ],
            const GroupTitle('Details'),
            RowGroup(children: [
              for (final (name, value) in [
                if (lead.about.isNotEmpty) ('They need', lead.about),
                ('Speak to', lead.contact),
                ('Place', lead.place),
                ('Machine', lead.machine),
                ('Value', lead.value),
                if (lead.addedBy.isNotEmpty) ('Added by', lead.addedBy),
              ])
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                    child: FactRow(name, value)),
            ]),
            const GroupTitle('More'),
            RowGroup(indent: 66, children: [
              LinkRow(Icons.history_rounded, 'Before this lead', 'What they bought, and older leads',
                  onTap: () => open(context, LeadHistoryPage(lead))),
              if (unfinished && (mine || model.role == AppRole.gmSales))
                LinkRow(Icons.edit_outlined, 'Change the details', 'Name, phone, site or machines',
                    onTap: () => open(context, EditLeadPage(lead))),
              if (mine && unfinished && model.quoteOf(lead) != null && lead.need != LeadNeed.shareQuotation)
                LinkRow(Icons.request_quote_outlined, 'Ask for a new quotation',
                    'When the machine or the price changes',
                    onTap: () => showAskQuotation(context, lead)),
              if (mine && lead.owes)
                LinkRow(Icons.event_repeat_rounded, 'They will pay on another day',
                    'Finance sees the new date', onTap: () async {
                  final day = await pickDay(context, days: 60);
                  if (day == null || !context.mounted) return;
                  await send(context, done: 'New date saved: ${shortDate(day)}',
                      (s) => s.post('/sales/leads/${lead.id}/payment-due',
                          {'paymentDueDate': isoDay(day)}));
                }),
              if (unfinished && lead.step.index < LeadStep.finance.index &&
                  (model.role == AppRole.gmSales || mine))
                LinkRow(Icons.swap_horiz_rounded, 'Give to somebody else',
                    'Another Sales Manager takes over',
                    onTap: () => giveToOther(context, lead)),
              if (unfinished && (mine || model.role == AppRole.gmSales || model.role == AppRole.ceo))
                LinkRow(Icons.close_rounded, 'We lost this one', 'Closes the lead, with the reason',
                    tone: Tone.red, onTap: () => markLost(context, lead)),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Only whoever works on a lead may book its visit. Everybody else can ask
/// them to: it lands in their tasks.
class _AskOwner extends StatefulWidget {
  const _AskOwner(this.lead);
  final Lead lead;
  @override
  State<_AskOwner> createState() => _AskOwnerState();
}

class _AskOwnerState extends State<_AskOwner> {
  bool _asked = false;
  @override
  Widget build(BuildContext context) {
    final lead = widget.lead, model = SampleScope.of(context);
    final who = lead.owner ?? (model.isLive ? null : AppRole.salesManager.person);
    if (who == null) return const SizedBox.shrink();
    return OutlinedButton.icon(
        onPressed: _asked ? null : () async {
          final ok = await send(context, done: '$who has it as a task now', (s) => s.post('/tasks', {
                'title': 'Schedule the visit: ${lead.customer}',
                'description': '${model.person} asks you to book the next visit for ${lead.customer} '
                    '(speak to: ${lead.contact}).',
                'assigneeId': lead.ownerId ?? who,
              }));
          if (ok && mounted) setState(() => _asked = true);
        },
        icon: Icon(_asked ? Icons.check_rounded : Icons.event_rounded, size: 20),
        label: Text(_asked ? 'Asked $who' : 'Ask $who to book the visit'));
  }
}
