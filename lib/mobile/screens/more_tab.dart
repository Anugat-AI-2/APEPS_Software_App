import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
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
        if (model.placesToChoose) ...[
          RowGroup(children: [
            LinkRow(Icons.storefront_rounded, model.workplace ?? 'All dealerships',
                'Where you are working. Tap to change', tone: Tone.green,
                onTap: () => _changePlace(context)),
          ]),
          const SizedBox(height: 10),
        ],
        BlobTiles([
          for (final (i, p) in role.moreOwn
              .where((p) => p.needs.isEmpty || p.needs.any(model.may))
              .indexed)
            BlobTile(p.icon, p.label, p.about,
                tone: i, onTap: () => openPage(context, p)),
        ]),
        const GroupTitle('For everyone'),
        _group(context, AppRole.moreEveryone),
      ],
    );
  }

  /// Lists and numbers then show this dealership, and new things belong to it.
  Future<void> _changePlace(BuildContext context) async {
    final model = SampleScope.of(context);
    final List<Choice<String>> all;
    try {
      all = await model.workplaces();
    } on ApiProblem catch (e) {
      if (context.mounted) showNote(context, e.text);
      return;
    }
    if (!context.mounted) return;
    final p = await pickOne(context, 'Where are you working?', all);
    if (p == null || !context.mounted) return;
    model.workAt(p.value.isEmpty ? null : p.value, p.title);
    showNote(context, p.value.isEmpty ? 'You see every dealership' : 'You see ${p.title} now');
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

