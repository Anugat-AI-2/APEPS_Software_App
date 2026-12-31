import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../lead_widgets.dart' show showBookVisit;
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'lead_form_page.dart';

/// The customer said yes to a price.
Future<void> showFinalPrice(BuildContext context, Lead lead) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) {
        final quote = SampleScope.of(sheet).quoteOf(lead);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Did they agree to this price?', style: AppText.pageTitle),
            const SizedBox(height: 12),
            SumRow('Customer', lead.customer),
            SumRow('Machine', lead.machine),
            SumRow('Price with tax', quote == null ? lead.value : rupees(quote.total),
                strong: true),
            const SizedBox(height: 16),
            PrimaryButton('Yes, this is the final price', icon: Icons.check_rounded,
                onPressed: () async {
              final save = SampleScope.of(sheet).agreePrice(lead);
              Navigator.of(sheet).pop();
              if (await saved(context, save) && context.mounted) {
                showNote(context, 'Final price saved. Now hand it to Finance.');
              }
            }),
            const SizedBox(height: 4),
            TextButton(
                onPressed: () => Navigator.of(sheet).pop(),
                child: const Text('Not yet')),
            Text('They want another price? Ask for a new quotation.',
                textAlign: TextAlign.center, style: AppText.meta),
          ]),
        );
      });

/// How the customer will pay. This gives the deal to Finance.
class HandOverPage extends StatefulWidget {
  const HandOverPage(this.lead, {super.key});
  final Lead lead;
  @override
  State<HandOverPage> createState() => _HandOverPageState();
}

class _HandOverPageState extends State<HandOverPage> {
  final _amount = TextEditingController();
  bool? _bank;
  DateTime? _day;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final work = SampleScope.of(context).handOver(widget.lead,
        amount: _bank! ? null : moneyIn(_amount), day: _bank! ? null : _day);
    if (!await saved(context, work) || !mounted) return;
    final pages = Navigator.of(context)..pop();
    showNote(pages.context, _bank!
        ? 'Saved. Add the bank\'s order when it comes.'
        : 'Finance will look for the money.');
  }

  @override
  Widget build(BuildContext context) {
    final ready = _bank == true || _bank == false && (moneyIn(_amount) ?? 0) > 0 && _day != null;
    Widget way(bool bank, IconData icon, String title, String text) => CompactRow(
        leading: IconTile(icon, size: 40),
        title: title,
        text: text,
        onTap: () => setState(() => _bank = bank),
        trailing: Icon(
            _bank == bank ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            color: _bank == bank ? AppColors.black : AppColors.inkMuted));
    return JobPage(
      title: 'Hand to Finance',
      actions: [
        PrimaryButton(_bank == null ? 'Choose how they pay' : 'Hand to Finance',
            icon: Icons.send_rounded, onPressed: ready ? _save : null),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text(widget.lead.customer, style: AppText.pageTitle)),
        const GroupTitle('How will they pay?'),
        RowGroup(indent: 66, children: [
          way(true, Icons.account_balance_outlined, 'A bank pays for it',
              'You add the bank\'s order, and the GM checks it'),
          way(false, Icons.payments_outlined, 'They pay an advance first',
              'Finance confirms when the money is there'),
        ]),
        if (_bank == false) ...[
          const SizedBox(height: 16),
          LabelField('How much will they pay first?', _amount, money: true,
              onChanged: () => setState(() {})),
          PickField('By which day?', _day == null ? null : longDate(_day!),
              icon: Icons.event_rounded, onTap: () async {
            final d = await pickDay(context, now: _day, days: 90);
            if (d != null) setState(() => _day = d);
          }),
        ],
      ],
    );
  }
}

/// The paper from the customer's bank.
class BankOrderPage extends StatefulWidget {
  const BankOrderPage(this.lead, {super.key});
  final Lead lead;
  @override
  State<BankOrderPage> createState() => _BankOrderPageState();
}

class _BankOrderPageState extends State<BankOrderPage> {
  PdfFile? _file;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context), file = _file;
    Future<void> choose() async {
      final f = await model.choosePdf(widget.lead.customer);
      if (f != null && mounted) setState(() => _file = f);
    }

    return JobPage(
      title: 'Bank\'s order',
      actions: [
        PrimaryButton(file == null ? 'Add the PDF' : 'Send to my GM',
            icon: file == null ? Icons.upload_file_rounded : Icons.send_rounded,
            onPressed: file == null
                ? choose
                : () async {
                    if (!await saved(context, model.addBankOrder(widget.lead, file)) ||
                        !context.mounted) {
                      return;
                    }
                    final pages = Navigator.of(context)..pop();
                    showNote(pages.context, 'Sent. Your GM will check it.');
                  }),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text(widget.lead.customer, style: AppText.pageTitle)),
        const Notice(Icons.info_outline_rounded,
            'The bank gives the customer a purchase order. Add the PDF of it here.',
            tone: Tone.blue),
        if (file != null)
          RowGroup(children: [
            CompactRow(
                leading: const IconTile(Icons.picture_as_pdf_outlined, tone: Tone.red, size: 40),
                title: file.name,
                text: 'Ready to send',
                trailing: SmallButton('Change', soft: true, onPressed: choose)),
          ]),
      ],
    );
  }
}

Future<void> markLost(BuildContext context, Lead lead) async {
  final why = await askReason(context,
      title: 'Why did we lose it?',
      text: 'This closes the lead. The answer helps us sell better.',
      button: 'Mark as lost',
      reasons: const ['Price was too high', 'Bought another brand', 'Work was cancelled',
        'No money now', 'Delivery was too slow']);
  if (why == null || !context.mounted) return;
  if (!await saved(context, SampleScope.of(context).loseLead(lead, why)) || !context.mounted) {
    return;
  }
  final pages = Navigator.of(context)..pop();
  showNote(pages.context, '${lead.customer} is marked as lost');
}

/// A booked visit goes to another day, or is called off.
Future<void> changeVisit(BuildContext context, Lead lead, DayEvent visit) async {
  final what = await pickOne(context, 'Visit on ${shortDate(visit.day)}', const [
    Choice(true, 'Move to another day', 'Choose a new day and time', Icons.event_repeat_rounded),
    Choice(false, 'Cancel this visit', 'Say why. You can book again later', Icons.close_rounded),
  ]);
  if (what == null || !context.mounted) return;
  await (what.value
      ? showBookVisit(context, lead, move: visit) : cancelVisit(context, lead, visit));
}

Future<void> cancelVisit(BuildContext context, Lead lead, DayEvent visit) async {
  final why = await askReason(context,
      title: 'Why cancel this visit?',
      text: 'You can book another day after this.',
      button: 'Cancel this visit',
      reasons: const ['Customer is away', 'Customer asked for another day',
        'I am on leave', 'Booked by mistake']);
  if (why == null || !context.mounted) return;
  await send(context, done: 'Visit cancelled',
      (s) => s.post('/sales/visits/${Uri.encodeComponent(visit.visit ?? lead.bookedVisit!)}/cancel',
          {'reason': why}));
}

Future<void> giveToOther(BuildContext context, Lead lead) async {
  final who = await pickSeller(context, title: 'Give it to whom?', but: lead.owner);
  if (who == null || !context.mounted) return;
  await send(context, done: '${lead.customer} is with ${who.title} now',
      (s) => s.post('/sales/leads/${lead.id}/reassign', {'assignedTo': who.value}));
}

/// Everything that happened with this customer before.
class LeadHistoryPage extends StatelessWidget {
  const LeadHistoryPage(this.lead, {super.key});
  final Lead lead;
  @override
  Widget build(BuildContext context) => JobPage(
        title: 'Before this lead',
        actions: const [],
        children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Text(lead.customer, style: AppText.pageTitle)),
          Loaded(
              load: (s) async => await s.get('/sales/leads/${lead.id}/history') as Json,
              builder: (context, h) {
                final sum = h['summary'] as Json, before = rowsOf(h['leads']);
                return Parts([
                  if (h['customer'] == null)
                    const Notice(Icons.fiber_new_rounded, 'This is a new customer.',
                        tone: Tone.blue)
                  else
                    FactCard([
                      ('Customer since', plainDate(h['customer']['since'])),
                      ('Machines', '${sum['machines']}'),
                      ('Paid in all', numOf(sum['totalAmount']) == 0
                          ? '' : rupees(numOf(sum['totalAmount']))),
                    ]),
                  const GroupTitle('What they bought'),
                  PurchaseList(rowsOf(h['purchases'])),
                  if (before.isNotEmpty) ...[
                    const GroupTitle('Other leads'),
                    RowGroup(indent: 66, children: [
                      for (final l in before)
                        CompactRow(
                            leading: IconTile(
                                l['status'] == 'closed_won'
                                    ? Icons.emoji_events_outlined
                                    : l['status'] == 'closed_lost'
                                        ? Icons.close_rounded : Icons.handshake_outlined,
                                tone: l['status'] == 'closed_won'
                                    ? Tone.green
                                    : l['status'] == 'closed_lost' ? Tone.red : Tone.blue,
                                size: 40),
                            title: '${l['title'] ?? 'Lead'}',
                            text: [
                              switch (l['status']) {
                                'closed_won' => 'Won', 'closed_lost' => 'Lost', _ => 'Still open',
                              },
                              if (l['createdAt'] != null) plainDate(l['createdAt']),
                              if (l['ownerName'] != null) '${l['ownerName']}',
                            ].join(', ')),
                    ]),
                  ],
                ]);
              }),
        ],
      );
}
