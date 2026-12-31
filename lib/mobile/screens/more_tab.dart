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
    final model = SampleScope.of(context), role = model.role;
    return CompactPage(
      title: 'More',
      subtitle: '${model.person}, ${model.place}',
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

