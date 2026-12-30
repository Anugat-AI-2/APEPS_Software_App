import 'package:flutter/material.dart';

import '../components.dart';
import '../guides.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';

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
    final found = guides.where((g) => g.matches(_search.text)).toList();
    return Scaffold(
      appBar: AppBar(
          backgroundColor: AppColors.pageTop,
          surfaceTintColor: Colors.transparent),
      body: PageBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
              child: Text('What do you want to do?', style: AppText.display)),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: AppText.body.copyWith(color: AppColors.ink),
              decoration: const InputDecoration(
                hintText: 'Type a word, like "photo"',
                prefixIcon: Icon(Icons.search_rounded))),
            const SizedBox(height: 16),
            if (found.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                    'No guide for that yet. Try another word, or ask a person below.',
                    style: AppText.body,
                    textAlign: TextAlign.center)),
            for (final g in found)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => GuidePage(guide: g))),
                  child: Row(children: [
                    IconTile(g.icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.title, style: AppText.title),
                          Text(g.length, style: AppText.meta),
                        ]),
                    ),
                    model.guidesDone.contains(g.id)
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.green, semanticLabel: 'Read')
                        : const Icon(Icons.chevron_right_rounded,
                            color: AppColors.inkMuted),
                  ]),
                ),
              ),
            const SectionTitle('Still stuck?'),
            OutlinedButton.icon(
              onPressed: () => showNote(
                  context, 'In the finished app this calls your administrator.'),
              icon: const Icon(Icons.call_outlined, size: 20),
              label: const Text('Call your administrator')),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                model.setTouring(true);
              },
              icon: const Icon(Icons.explore_outlined, size: 20),
              label: const Text('Show me around again')),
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
    model.openTab(widget.guide.place.index);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.guide.steps;
    final last = _page == steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.pageTop,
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
                          Container(
                            width: 168,
                            height: 168,
                            decoration: const BoxDecoration(
                                color: AppColors.amberSoft,
                                shape: BoxShape.circle),
                            child: Icon(s.icon, size: 76, color: AppColors.navy)),
                          const SizedBox(height: 32),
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
