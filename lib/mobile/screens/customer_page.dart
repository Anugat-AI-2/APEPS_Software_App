import 'package:flutter/material.dart';

import '../components.dart';
import '../lead_widgets.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

/// One customer: what to do next at the top, who to call, then the details.
class CustomerPage extends StatelessWidget {
  const CustomerPage({super.key, required this.lead});
  final Lead lead;

  @override
  Widget build(BuildContext context) {
    SampleScope.of(context); // rebuild when the lead moves on
    Widget contact(IconData icon, String label, String note) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => showNote(context, note),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .13),
                      borderRadius: BorderRadius.circular(18)),
                  child: Icon(icon, color: Colors.white)),
                const SizedBox(height: 6),
                FittedBox(
                  child: Text(label,
                      style: AppText.meta.copyWith(color: Colors.white))),
              ]),
            ),
          ),
        );
    return Scaffold(
      body: PageBackground(
        child: TabPage(
          header: Column(children: [
            Row(children: [
              IconButton(
                tooltip: 'Back',
                color: Colors.white,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded)),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => openHelp(context),
                icon: const Icon(Icons.help_outline_rounded, size: 20),
                label: const Text('Help')),
            ]),
            const SizedBox(height: 6),
            Monogram(lead.customer, size: 76),
            const SizedBox(height: 12),
            Text(lead.customer,
                textAlign: TextAlign.center,
                style: AppText.display.copyWith(color: Colors.white)),
            Text('${lead.contact}, ${lead.place}',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: AppColors.onNavySoft)),
            const SizedBox(height: 16),
            Row(children: [
              contact(Icons.call_rounded, 'Call',
                  'In the finished app this calls ${lead.contact}.'),
              contact(Icons.chat_rounded, 'WhatsApp',
                  'In the finished app this opens WhatsApp.'),
              contact(Icons.directions_rounded, 'Directions',
                  'In the finished app this opens Google Maps.'),
            ]),
            const SizedBox(height: 10),
          ]),
          children: [
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StepTrack(lead.step),
                  const SizedBox(height: 18),
                  const Text('What happens next', style: AppText.meta),
                  const SizedBox(height: 2),
                  Text(lead.next, style: AppText.section),
                  if (lead.need != LeadNeed.nothing) ...[
                    const SizedBox(height: 16),
                    PrimaryButton(lead.need.label,
                        icon: lead.need.icon,
                        amber: true,
                        onPressed: () => lead.need.run(context, lead)),
                  ],
                ]),
            ),
            const SectionTitle('Details'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Column(children: [
                FactRow('Place', lead.place),
                FactRow('Machine', lead.machine),
                FactRow('Value', lead.value),
                if (lead.visitTime != null) FactRow('Visit', lead.visitTime!),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
