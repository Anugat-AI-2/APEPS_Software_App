import 'package:flutter/material.dart';

import '../components.dart';
import '../dates.dart';
import '../guides.dart';
import '../lead_widgets.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

class HomeTourKeys {
  final attendance = GlobalKey();
  final nextVisit = GlobalKey();
  final needsYou = GlobalKey();
  final help = GlobalKey();
}

/// The day in the order it happens: arrive, visit, then what is waiting.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.keys});
  final HomeTourKeys keys;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final now = nowInIndia();
    final visit = model.nextVisit;
    final needs = model.needsYou;
    return TabPage(
      header: Column(children: [
        HeaderRow(
          leading: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: AppColors.amber),
            child: const PersonAvatar(size: 46)),
          title: '${greetingFor(now)}, ${SampleModel.firstName}',
          subtitle: longDate(now),
          helpKey: keys.help,
          onHelp: () => openHelp(context)),
        const SizedBox(height: 22),
      ]),
      children: [
        _Attendance(key: keys.attendance),
        if (visit != null) ...[
          const SectionTitle('Next visit'),
          _NextVisit(key: keys.nextVisit, lead: visit),
        ],
        if (needs.isNotEmpty)
          Column(
            key: keys.needsYou,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle('Needs you', count: needs.length),
              for (final lead in needs) NeedCard(lead),
            ]),
        const SectionTitle('This month'),
        const _Month(),
        if (!model.guideCardHidden) ...[
          const SizedBox(height: 24),
          const _GuideCard(),
        ],
      ],
    );
  }
}

class _Attendance extends StatelessWidget {
  const _Attendance({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final at = model.checkedInAt;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: at == null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const IconTile(Icons.wb_sunny_rounded, tone: Tone.amber, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Have you reached work?', style: AppText.section),
                      Text('Work starts at 9:30 am', style: AppText.body),
                    ]),
                ),
              ]),
              const SizedBox(height: 16),
              PrimaryButton('I am here',
                  icon: Icons.how_to_reg_rounded,
                  amber: true,
                  onPressed: model.checkIn),
            ])
          : Row(children: [
              const IconTile(Icons.check_rounded, tone: Tone.green, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('You came in at $at', style: AppText.section),
                    const Text('Raipur office', style: AppText.body),
                  ]),
              ),
            ]),
    );
  }
}

class _NextVisit extends StatelessWidget {
  const _NextVisit({super.key, required this.lead});
  final Lead lead;
  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => openCustomer(context, lead),
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(children: [
            const MapStrip(),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(99)),
                child: Text('Today, ${lead.visitTime}',
                    style: AppText.meta.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700))),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Monogram(lead.customer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(lead.customer, style: AppText.section),
                      Text('${lead.place}\n${lead.machine}', style: AppText.meta),
                    ]),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Directions',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(52),
                    foregroundColor: AppColors.blue,
                    backgroundColor: AppColors.blueSoft,
                    side: BorderSide.none),
                  onPressed: () => showNote(
                      context, 'In the finished app this opens Google Maps.'),
                  icon: const Icon(Icons.directions_rounded, size: 26)),
              ]),
              const SizedBox(height: 16),
              PrimaryButton(lead.need.label,
                  icon: lead.need.icon,
                  onPressed: () => lead.need.run(context, lead)),
            ]),
          ),
        ]),
      );
}

class _Month extends StatelessWidget {
  const _Month();
  @override
  Widget build(BuildContext context) {
    final m = SampleScope.of(context);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: AppCard(
            child: Column(children: [
              const Text('Visits', style: AppText.title),
              const SizedBox(height: 12),
              Ring(
                value: m.visitsCounted / m.visitsTarget,
                size: 112,
                color: AppColors.blue,
                track: AppColors.blueSoft,
                child: Column(children: [
                  Text('${m.visitsCounted}', style: AppText.display),
                  Text('of ${m.visitsTarget}', style: AppText.meta),
                ])),
              const SizedBox(height: 10),
              Text(
                  m.visitsWaiting == 0
                      ? '${m.visitsTarget - m.visitsCounted} to go'
                      : '${m.visitsWaiting} waiting for approval',
                  textAlign: TextAlign.center,
                  style: AppText.meta),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppCard(
            color: AppColors.navy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Machines sold',
                  style: AppText.title.copyWith(color: Colors.white)),
              const Spacer(),
              const SizedBox(height: 12),
              Text('${m.machinesSold}',
                  style: AppText.display
                      .copyWith(color: Colors.white, fontSize: 52, height: 1)),
              const SizedBox(height: 12),
              Row(children: [
                for (var i = 0; i < m.machinesTarget; i++)
                  Expanded(
                    child: Container(
                      height: 22,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: i < m.machinesSold
                            ? AppColors.amber
                            : Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(6)))),
              ]),
              const SizedBox(height: 10),
              Text('Your target is ${m.machinesTarget}',
                  style: AppText.meta.copyWith(color: AppColors.onNavySoft)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard();
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return AppCard(
      color: AppColors.amberSoft,
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('New to the app?', style: AppText.section),
            const SizedBox(height: 2),
            Text('${guides.length} short guides show you each job.',
                style: AppText.body),
            const SizedBox(height: 6),
            Wrap(children: [
              TextButton(
                style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 18)),
                onPressed: () => openHelp(context),
                child: const Text('See guides')),
              TextButton(
                onPressed: model.hideGuideCard,
                child: const Text('Hide this')),
            ]),
          ]),
        ),
        Image.asset('assets/mobile/pointing_clock.png',
            height: 104, excludeFromSemantics: true),
      ]),
    );
  }
}
