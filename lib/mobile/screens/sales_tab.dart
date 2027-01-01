import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';
import 'lead_form_page.dart';

/// Every customer, with the ones waiting on you first.
class SalesTab extends StatefulWidget {
  const SalesTab({super.key, this.title = 'Sales'});
  final String title;
  @override
  State<SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<SalesTab> {
  final _search = TextEditingController();

  /// Null shows everyone.
  LeadStep? _step;
  bool _lost = false;
  final _picked = <String, String>{};
  static final _by = [
    Sieve<Lead>('Order size', (l) => [moneyStep(l.lakh * 100000)], order: moneySteps),
    Sieve<Lead>('Machine', (l) => [for (final w in l.wants) w.model]),
    Sieve<Lead>('Added by', (l) => [l.addedBy]),
    Sieve<Lead>('Where from', (l) => l.cameFrom, order: Lead.waysIn),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
        _step = null;
        _lost = false;
        _picked.clear();
        _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final query = _search.text.trim().toLowerCase();
    final all = _lost ? model.lostLeads : model.leads;
    final found = all
        .where((l) =>
            (_step == null || l.step == _step) &&
            Sieves.lets(l, _by, _picked) &&
            '${l.customer} ${l.contact} ${l.place} ${l.machine} ${l.owner ?? ''} ${l.about}'
                .toLowerCase()
                .contains(query))
        .toList();
    // Only the person who visits has a turn; the others follow along.
    final mine = model.role.visits;
    final waiting = found.where((l) => mine && l.need != LeadNeed.nothing).toList();
    final moving = found.where((l) => !waiting.contains(l)).toList();

    return CompactPage(
      title: widget.title,
      subtitle: '${model.leads.length} customers',
      onHelp: () => openHelp(context),
      footer: !model.may('sales.create_lead')
          ? null
          : PrimaryButton('Add a lead',
              icon: Icons.add_rounded, onPressed: () => open(context, const AddLeadPage())),
      children: [
        _Pipeline(model.leads),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          style: AppText.body.copyWith(color: AppColors.ink),
          decoration: InputDecoration(
            hintText: 'Find a customer or place',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.close_rounded))),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            ChoicePill('All',
                selected: _step == null && !_lost,
                onTap: () => setState(() {
                      _step = null;
                      _lost = false;
                    })),
            for (final s in LeadStep.values) ...[
              const SizedBox(width: 8),
              ChoicePill(s.label,
                  selected: _step == s, onTap: () => setState(() {
                        _step = s;
                        _lost = false;
                      })),
            ],
            const SizedBox(width: 8),
            ChoicePill('Lost', selected: _lost, onTap: () => setState(() {
                  _step = null;
                  _lost = true;
                })),
          ]),
        ),
        const SizedBox(height: 8),
        Sieves<Lead>(all, _by, picked: _picked, onChanged: () => setState(() {})),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 56),
            child: Column(children: [
              const IconTile(Icons.search_off_rounded, tone: Tone.grey, size: 64),
              const SizedBox(height: 14),
              const Text('No customers here', style: AppText.section),
              const SizedBox(height: 4),
              TextButton(
                  onPressed: _clear, child: const Text('Show all customers')),
            ]),
          ),
        if (waiting.isNotEmpty) ...[
          GroupTitle('Your turn', count: waiting.length),
          RowGroup(indent: 66, children: [for (final l in waiting) LeadRow(l)]),
        ],
        if (moving.isNotEmpty) ...[
          GroupTitle(_lost ? 'Lost' : mine ? 'Nothing to do now' : 'Open leads'),
          RowGroup(indent: 66, children: [for (final l in moving) LeadRow(l)]),
        ],
      ],
    );
  }
}

/// All open business in one bar, split by how far each customer has come.
class _Pipeline extends StatelessWidget {
  const _Pipeline(this.leads);
  final List<Lead> leads;
  static const _colors = {
    LeadStep.intro: AppColors.marigold,
    LeadStep.price: AppColors.sky,
    LeadStep.finance: Color(0xFF7EDCB0),
  };
  @override
  Widget build(BuildContext context) {
    int lakh(LeadStep s) =>
        leads.where((l) => l.step == s).fold(0, (sum, l) => sum + l.lakh);
    final total = leads.fold(0, (sum, l) => sum + l.lakh);
    return BlobCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Overline('Total value', color: Colors.white),
        Text(_money(total), style: AppText.display.copyWith(color: Colors.white)),
        const SizedBox(height: 10),
        Row(children: [
          for (final e in _colors.entries)
            Expanded(
              flex: lakh(e.key),
              child: Container(
                height: 6,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                    color: e.value, borderRadius: BorderRadius.circular(9)))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final e in _colors.entries)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.circle, size: 9, color: e.value),
                    const SizedBox(width: 5),
                    Text(e.key.label, style: AppText.meta.copyWith(color: Colors.white)),
                  ]),
                  Text(_money(lakh(e.key)), style: AppText.row.copyWith(color: Colors.white)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }

  static String _money(int lakh) => lakh < 100
      ? '₹$lakh lakh'
      : '₹${(lakh / 100).toStringAsFixed(2)} Cr';
}
