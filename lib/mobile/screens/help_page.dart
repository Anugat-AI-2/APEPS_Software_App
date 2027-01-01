import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../guides.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'everyone_pages.dart';

void openHelp(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const HelpPage()));

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});
  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final found = guidesFor(model.role).where((g) => g.matches(_search.text)).toList();
    return Scaffold(
      appBar: AppBar(
          backgroundColor: AppColors.canvas,
          surfaceTintColor: Colors.transparent),
      body: PageBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            HeroCard('', 'What do you want to do?', icon: Icons.menu_book_rounded,
                note: '${guidesFor(model.role).length} short guides for your job',
                below: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: AppText.body.copyWith(color: AppColors.ink),
              decoration: const InputDecoration(
                hintText: 'Type a word, like "photo"',
                prefixIcon: Icon(Icons.search_rounded)))),
            const SizedBox(height: 10),
            if (found.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                    'No guide for that yet. Try another word, or ask a person below.',
                    style: AppText.body,
                    textAlign: TextAlign.center)),
            if (found.isNotEmpty)
              RowGroup(indent: 66, children: [
                for (final g in found)
                  CompactRow(
                    leading: IconTile(g.icon, size: 40),
                    title: g.title,
                    text: g.length,
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => GuidePage(guide: g))),
                    trailing: model.guidesDone.contains(g.id)
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.green, semanticLabel: 'Read')
                        : const Icon(Icons.chevron_right_rounded,
                            color: AppColors.inkMuted)),
              ]),
            const GroupTitle('Still stuck?'),
            RowGroup(indent: 66, children: [
              LinkRow(Icons.auto_awesome_rounded, 'Ask APEPS', 'Type or say your question',
                  tone: Tone.amber, onTap: () => openPage(context, AppPage.assistant)),
              LinkRow(Icons.play_circle_outline_rounded, 'How-to videos', 'Watch how a job is done',
                  onTap: () => openPage(context, AppPage.videos)),
              CompactRow(
                leading: const IconTile(Icons.support_agent_rounded, tone: Tone.green, size: 40),
                title: 'Ask a person',
                text: 'Your administrator answers in the app',
                onTap: () => open(context, const AskPersonPage()),
                trailing: const Icon(Icons.chevron_right_rounded,
                    color: AppColors.inkMuted)),
              CompactRow(
                leading: const IconTile(Icons.explore_outlined, tone: Tone.amber, size: 40),
                title: 'Show me around again',
                text: 'Replays the tour of the app',
                onTap: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  model.setTouring(true);
                },
                trailing: const Icon(Icons.chevron_right_rounded,
                    color: AppColors.inkMuted)),
            ]),
          ],
        ),
      ),
    );
  }
}

/// One step on the screen at a time, then straight to the right place.
class GuidePage extends StatefulWidget {
  const GuidePage({super.key, required this.guide});
  final Guide guide;
  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(page,
      duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  void _finish() {
    final model = SampleScope.of(context);
    model.finishGuide(widget.guide.id);
    openPage(context, widget.guide.place);
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.guide.steps;
    final last = _page == steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(widget.guide.title, style: AppText.section),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ProgressLine(
                value: (_page + 1) / steps.length, color: AppColors.amber)),
        ),
      ),
      body: PageBackground(
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  for (final (i, s) in steps.indexed)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 20),
                        child: Column(children: [
                          SizedBox(
                            height: 250,
                            width: double.infinity,
                            child: BlobCard(
                              tone: const [1, 0, 4, 3, 5][i % 5],
                              child: Center(
                                child: Container(
                                  width: 128,
                                  height: 128,
                                  decoration: const BoxDecoration(
                                      color: Colors.white, shape: BoxShape.circle),
                                  child: Icon(s.icon, size: 62, color: AppColors.ink)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text('Step ${i + 1} of ${steps.length}',
                              style: AppText.meta),
                          const SizedBox(height: 6),
                          Text(s.title,
                              style: AppText.display,
                              textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          Text(s.text,
                              style: AppText.body.copyWith(fontSize: 17),
                              textAlign: TextAlign.center),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Row(children: [
                if (_page > 0) ...[
                  OutlinedButton(
                      onPressed: () => _go(_page - 1),
                      child: const Text('Back')),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PrimaryButton(last ? 'Take me there' : 'Next',
                      amber: last,
                      onPressed: last ? _finish : () => _go(_page + 1)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
