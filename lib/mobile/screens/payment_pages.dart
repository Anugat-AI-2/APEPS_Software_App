import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'help_page.dart';

/// Finance's desk: deals to confirm, then money still to come.
class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key});
  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  static const _all = 'All dealerships';
  int _part = 0;
  String _place = _all;

  @override
  Widget build(BuildContext context) {
    final all = SampleScope.of(context).workOn(AppPage.payments);
    Deal deal(WorkItem w) => w.job! as Deal;
    bool due(WorkItem w) => deal(w).step == DealStep.due;
    final here =
        all.where((w) => _place == _all || deal(w).dealership == _place).toList();
    final open = here.where((w) => w.result == null).toList();
    final confirm = open.where((w) => !due(w)).toList();
    final dues = open.where(due).toList();
    final done = here.where((w) => w.result != null && due(w) == (_part == 1)).toList();
    final list = _part == 0 ? confirm : dues;
    int sum(Iterable<WorkItem> w) => w.fold(0, (s, x) => s + deal(x).left);
    return CompactPage(
      title: 'Payments',
      subtitle: open.isEmpty ? 'Nothing is waiting' : '${open.length} waiting for you',
      onHelp: () => openHelp(context),
      children: [
        Segments([('To confirm', confirm.length), ('Money due', dues.length)],
            index: _part, onTap: (i) => setState(() => _part = i)),
        const SizedBox(height: 10),
        PillRow([_all, ...{for (final w in all) deal(w).dealership}],
            selected: _place, onTap: (p) => setState(() => _place = p)),
        const SizedBox(height: 12),
        if (_part == 1 && dues.isNotEmpty) ...[
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Still to come', style: AppText.meta),
              Text(shortRupees(sum(dues)), style: AppText.display),
              if (dues.any((w) => w.late))
                Text('${shortRupees(sum(dues.where((w) => w.late)))} of it is late',
                    style: AppText.meta.copyWith(color: AppColors.red)),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        if (list.isEmpty)
          const RowGroup(children: [
            CompactRow(
                leading: IconTile(Icons.check_rounded, tone: Tone.green, size: 40),
                title: 'All clear',
                text: 'New ones will show up here'),
          ])
        else
          RowGroup(indent: 66, children: [for (final w in list) WorkRow(w)]),
        if (done.isNotEmpty) ...[
          const GroupTitle('Done today'),
          RowGroup(indent: 66, children: [for (final w in done) WorkRow(w)]),
        ],
      ],
    );
  }
}

/// One deal: what was agreed, what came in, and the box to record more.
class DealPage extends StatefulWidget {
  const DealPage(this.item, {super.key});
  final WorkItem item;
  @override
  State<DealPage> createState() => _DealPageState();
}

class _DealPageState extends State<DealPage> {
  late final Deal d = widget.item.job! as Deal;
  late final _amount = TextEditingController(text: groupDigits('${d.expected}'));
  final _reference = TextEditingController();
  bool _tried = false;

  bool get _takesMoney => d.step != DealStep.sign;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  String? get _amountError {
    final n = moneyIn(_amount) ?? 0;
    return n == 0
        ? 'Enter the amount that arrived'
        : n > d.left ? 'Only ${rupees(d.left)} is still due' : null;
  }

  String? get _referenceError =>
      _reference.text.trim().isEmpty ? 'Copy it from the bank statement' : null;

  void _finish(bool yes, String result, [String reason = '']) {
    SampleScope.of(context).decide(widget.item, yes, result, reason);
    final page = Navigator.of(context)..pop();
    showNote(page.context, '${d.customer}: ${result.toLowerCase()}');
  }

  void _yes() {
    if (!_takesMoney) return _finish(true, 'Ready to sign');
    setState(() => _tried = true);
    if (_amountError != null || _referenceError != null) return;
    final amount = moneyIn(_amount)!;
    d.received += amount;
    _finish(true, d.left == 0
        ? 'Paid in full'
        : '${shortRupees(amount)} received, ${shortRupees(d.left)} still due');
  }

  Future<void> _no() async {
    final waiting = d.step == DealStep.bank || d.step == DealStep.due;
    final first = d.by.split(' ').first;
    final reason = await askReason(context,
        title: waiting ? 'Not received yet' : 'Send it back to $first',
        text: '$first will see this and follow up.',
        button: waiting ? 'Tell $first' : 'Send it back',
        reasons: waiting
            ? const ['Nothing in the bank', 'The cheque came back', 'Asked for more time']
            : const ['The advance has not arrived', 'The price does not match', 'Papers are missing']);
    if (reason == null || !mounted) return;
    _finish(false, waiting ? 'Not received yet' : 'Sent back', reason);
  }

  @override
  Widget build(BuildContext context) => JobPage(
        title: d.customer,
        note: d.dealership,
        actions: [
          PrimaryButton(
              switch (d.step) {
                DealStep.advance => 'The advance has arrived',
                DealStep.sign => 'Yes, ready to sign',
                _ => 'Record this payment',
              },
              icon: Icons.check_rounded,
              onPressed: _yes),
          OutlinedButton(
              onPressed: _no,
              child: Text(d.step == DealStep.bank || d.step == DealStep.due
                  ? 'Not received yet'
                  : 'Send it back')),
        ],
        children: [
          Notice(
              widget.item.late
                  ? Icons.error_outline_rounded
                  : Icons.info_outline_rounded,
              switch (d.step) {
                DealStep.advance =>
                  'The customer pays ${shortRupees(d.expected)} to book. Check that it reached the bank.',
                DealStep.bank =>
                  'The bank is paying for this machine. The GM has checked the bank\'s order.',
                DealStep.sign =>
                  '${d.by} has handed this deal over. Check that it is ready to sign.',
                DealStep.due => '${d.dueText}. ${d.by} is following up.',
              },
              tone: widget.item.late ? Tone.red : Tone.blue),
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Still due', style: AppText.meta),
              Text(shortRupees(d.left), style: AppText.display),
              const SizedBox(height: 8),
              ProgressLine(value: d.received / d.price, color: AppColors.green),
              const SizedBox(height: 8),
              SumRow('Received', rupees(d.received)),
              SumRow('Agreed price', rupees(d.price)),
              SumRow('Machine', d.machine),
              SumRow('Sold by', d.by),
            ]),
          ),
          const SizedBox(height: 18),
          if (_takesMoney) ...[
            LabelField('Amount that arrived', _amount,
                money: true,
                onChanged: () => setState(() {}),
                help: shortRupees(moneyIn(_amount) ?? 0),
                error: _tried ? _amountError : null),
            LabelField('Bank reference', _reference,
                hint: 'From the bank statement',
                onChanged: () => setState(() {}),
                error: _tried ? _referenceError : null),
          ],
        ],
      );
}
