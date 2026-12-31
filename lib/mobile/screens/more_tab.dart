import 'package:flutter/material.dart';

import '../compact.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'help_page.dart';

/// Everything that is not one of the four main buttons.
class MoreTab extends StatelessWidget {
  const MoreTab({super.key});
  @override
  Widget build(BuildContext context) {
    final role = SampleScope.of(context).role;
    return CompactPage(
      title: 'More',
      subtitle: '${role.person}, ${role.place}',
      onHelp: () => openHelp(context),
      children: [
        const ViewAsStrip(),
        _group(context, role.moreOwn),
        const GroupTitle('For everyone'),
        _group(context, AppRole.moreEveryone),
      ],
    );
  }

  Widget _group(BuildContext context, List<AppPage> pages) =>
      RowGroup(indent: 66, children: [
        for (final p in pages)
          CompactRow(
            leading: IconTile(p.icon, size: 40),
            title: p.label,
            text: p.about,
            onTap: () => openPage(context, p),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: AppColors.inkMuted)),
      ]);
}

/// The CEO's numbers, read from top to bottom.
class AnalyticsTab extends StatelessWidget {
  const AnalyticsTab({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return CompactPage(
      title: 'Analytics',
      subtitle: 'This month, all dealerships',
      onHelp: () => openHelp(context),
      children: [
        StatRow(model.stats),
        for (final f in model.facts) FactGroup(f),
        const FactGroup(Facts('Why deals were lost', [
          Fact('Price too high', '6', 'Half of all lost deals', part: .5),
          Fact('Bought elsewhere', '4', 'Mostly excavators', part: .33),
          Fact('Loan not approved', '2', 'Both in Bastar', part: .17),
        ], icon: Icons.trending_down_rounded)),
      ],
    );
  }
}
