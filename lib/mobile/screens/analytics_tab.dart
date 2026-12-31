import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'help_page.dart';

/// The CEO's numbers, read from top to bottom. Every bar has its number
/// beside it, so nothing depends on colour or on tapping.
class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({super.key});
  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  int _period = 0;

  @override
  Widget build(BuildContext context) {
    final periods = SampleScope.of(context).numbers;
    final p = periods[_period];
    final most = p.places.fold(0.0, (a, b) => a > b.$2 ? a : b.$2);
    final names = p.stageNames ?? [for (final s in LeadStep.values) s.label];
    final leads = p.leadsAtStage.first, heat = p.heat.fold(0, (a, b) => a + b);
    return CompactPage(
      title: 'Analytics',
      subtitle: 'All dealerships together',
      onHelp: () => openHelp(context),
      children: [
        if (periods.length > 1) ...[
          Segments([for (final x in periods) (x.label, 0)],
              index: _period, onTap: (i) => setState(() => _period = i)),
          const SizedBox(height: 12),
        ],
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(periods.length > 1 ? 'Orders won' : 'Orders won so far',
                style: AppText.meta),
            Text('₹${p.wonCr.toStringAsFixed(p.wonCr < 1 ? 2 : 1)} Cr', style: AppText.display),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _small('${p.winRate}%', 'of leads won'),
              _small('${p.open}', 'open leads'),
              _small(groupDigits('${p.visits}'), 'visits'),
            ]),
          ]),
        ),
        const GroupTitle('How far leads get'),
        _bars([
          for (final (i, name) in names.indexed)
            (name, '${p.leadsAtStage[i]}', share(p.leadsAtStage[i], leads),
                i == 0 ? null
                    : '${(share(p.leadsAtStage[i], leads) * 100).round()}% of all leads'),
        ]),
        const GroupTitle('Won by dealership'),
        _bars([
          for (final (name, won, orders, open, value) in p.places)
            (name, '₹${won.toStringAsFixed(won < 1 ? 2 : 1)} Cr', share(won, most),
                '$orders orders. $open open leads worth ₹$value Cr'),
        ]),
        const GroupTitle('How interested open leads are'),
        _bars([
          for (final (i, name) in const ['Hot', 'Warm', 'Cold'].indexed)
            (name, '${p.heat[i]}', share(p.heat[i], heat),
                '${(share(p.heat[i], heat) * 100).round()}% of open leads'),
        ]),
        const GroupTitle('Sales Managers'),
        RowGroup(indent: 66, children: [
          for (final (name, won, all, visits) in p.people)
            CompactRow(
              leading: Monogram(name, size: 40),
              title: name,
              text: '${groupDigits('$visits')} visits, $all leads',
              trailing: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('$won won', style: AppText.row),
                  Text('${(share(won, all) * 100).round()}%', style: AppText.meta),
                ]))),
        ]),
        for (final f in SampleScope.of(context).facts)
          if (f.title == 'Late work') FactGroup(f),
      ],
    );
  }

  Widget _small(String value, String name) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: AppText.section),
          Text(name, style: AppText.meta),
        ]),
      );

  /// One measure, one colour: longer is more.
  Widget _bars(List<(String, String, double, String?)> rows) => AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (name, value, part, note) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(name, style: AppText.row)),
                  Text(value, style: AppText.row),
                ]),
                const SizedBox(height: 5),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: part.clamp(0, 1).toDouble(),
                    child: Container(
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppColors.blue,
                        borderRadius:
                            BorderRadius.horizontal(right: Radius.circular(4)))))),
                if (note != null) ...[
                  const SizedBox(height: 4),
                  Text(note, style: AppText.meta),
                ],
              ]),
            ),
        ]),
      );
}
