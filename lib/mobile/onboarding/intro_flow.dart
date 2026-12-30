import 'package:flutter/material.dart';

import '../components.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';

/// First run: three short pages, "Is this you?", then the phone permissions,
/// each with its reason. Ends on Home, where the tour starts.
class IntroFlow extends StatefulWidget {
  const IntroFlow({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<IntroFlow> createState() => _IntroFlowState();
}

class _IntroFlowState extends State<IntroFlow> {
  static const _last = 4;
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(page,
      duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_page - 1);
      },
      child: Scaffold(
        body: PageBackground(
          child: SafeArea(
            child: Column(children: [
              _TopRow(
                page: _page,
                count: _last + 1,
                onBack: _page == 0 ? null : () => _go(_page - 1),
                onSkip: _page < 3 ? () => _go(3) : null,
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (p) => setState(() => _page = p),
                  // The last two are answered with their buttons, not swiped.
                  physics: _page >= 3
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  children: [
                    _IntroPage(
                      picture: const _ClockPicture(),
                      title: 'Your whole day, on one screen',
                      text: 'Open the app and see what needs you first: '
                          'visits, tasks and customers waiting.',
                      button: 'Next',
                      onPressed: () => _go(1),
                    ),
                    _IntroPage(
                      picture: const _VisitPicture(),
                      title: 'Every visit counts',
                      text: 'Take a photo at the site. The app adds the time '
                          'and place, and your GM can check it the same day.',
                      button: 'Next',
                      onPressed: () => _go(2),
                    ),
                    _IntroPage(
                      picture: const _GuidePicture(),
                      title: 'Stuck? Help is one tap away',
                      text: 'Short guides show you each job step by step. '
                          'Look for Help at the top of the screen.',
                      button: 'Get started',
                      onPressed: () => _go(3),
                    ),
                    _IsThisYou(onYes: () => _go(4)),
                    _Permissions(onDone: widget.onDone),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.page, required this.count, this.onBack, this.onSkip});
  final int page, count;
  final VoidCallback? onBack, onSkip;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: SizedBox(
          height: 48,
          child: Row(children: [
            SizedBox(
              width: 72,
              child: onBack == null
                  ? null
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Back',
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded)),
                    ),
            ),
            Expanded(
              child: Semantics(
                label: 'Step ${page + 1} of $count',
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == page ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == page
                              ? AppColors.amber
                              : i < page
                                  ? AppColors.navy
                                  : const Color(0xFFCBD3DE),
                          borderRadius: BorderRadius.circular(99)),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: onSkip == null
                  ? null
                  : TextButton(onPressed: onSkip, child: const Text('Skip')),
            ),
          ]),
        ),
      );
}

/// Content scrolls if the text is large; the button stays under the thumb.
class _StepLayout extends StatelessWidget {
  const _StepLayout({required this.body, required this.actions});
  final List<Widget> body;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: actions),
        ),
      ]);
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.picture, required this.title, required this.text,
    required this.button, required this.onPressed});
  final Widget picture;
  final String title, text, button;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => _StepLayout(
        body: [
          Container(
            height: 380,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFE9BF), Color(0xFFF9BE55)])),
            child: ExcludeSemantics(
              child: Stack(alignment: Alignment.center, children: [
                Positioned(
                  right: -70,
                  top: -60,
                  child: AnugatStar(
                      size: 280, color: Colors.white.withValues(alpha: .38))),
                picture,
              ]),
            ),
          ),
          const SizedBox(height: 28),
          Text(title, style: AppText.display),
          const SizedBox(height: 10),
          Text(text, style: AppText.body.copyWith(fontSize: 17)),
        ],
        actions: [PrimaryButton(button, onPressed: onPressed)],
      );
}

class _Halo extends StatelessWidget {
  const _Halo({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 270, height: 270,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                  colors: [Color(0xB3FFFFFF), Color(0x00FFFFFF)])),
          ),
          child,
        ],
      );
}

class _ClockPicture extends StatelessWidget {
  const _ClockPicture();
  @override
  Widget build(BuildContext context) => _Halo(
        child: Image.asset('assets/mobile/pointing_clock.png', height: 300));
}

/// A small copy of the real visit card, so the picture teaches the screen.
class _VisitPicture extends StatelessWidget {
  const _VisitPicture();
  @override
  Widget build(BuildContext context) => _Halo(
        child: MediaQuery.withNoTextScaling(
          child: SizedBox(
            width: 250,
            child: AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SitePhoto(height: 128),
                  const SizedBox(height: 12),
                  const Text('Mahanadi Infra', style: AppText.title),
                  const Text('Siltara, Raipur · 11:04 am', style: AppText.meta),
                  const SizedBox(height: 10),
                  const StatusPill('Checked by your GM',
                      icon: Icons.verified_rounded, tone: Tone.green),
                ],
              ),
            ),
          ),
        ),
      );
}

class _GuidePicture extends StatelessWidget {
  const _GuidePicture();
  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String text, Tone tone) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              IconTile(icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: AppText.title)),
              const Icon(Icons.play_circle_fill_rounded, color: AppColors.navy),
            ]),
          ),
        );
    return _Halo(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 280,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            row(Icons.how_to_reg_outlined, 'Mark attendance', Tone.green),
            row(Icons.photo_camera_outlined, 'Log a visit', Tone.amber),
            row(Icons.request_quote_outlined, 'Share a quotation', Tone.blue),
          ]),
        ),
      ),
    );
  }
}

class _IsThisYou extends StatelessWidget {
  const _IsThisYou({required this.onYes});
  final VoidCallback onYes;
  @override
  Widget build(BuildContext context) => _StepLayout(
        body: [
          const Text('Is this you?', style: AppText.display),
          const SizedBox(height: 8),
          Text('Check your details before you go on.',
              style: AppText.body.copyWith(fontSize: 17)),
          const SizedBox(height: 24),
          AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const PersonAvatar(size: 104),
              const SizedBox(height: 16),
              const Text(SampleModel.personName,
                  style: AppText.pageTitle, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              const Text('${SampleModel.jobRole}\n${SampleModel.place}',
                  style: AppText.body, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              const StatusPill('Employee ID  HG-0000',
                  icon: Icons.badge_outlined, tone: Tone.grey),
            ]),
          ),
        ],
        actions: [
          PrimaryButton('Yes, that is me',
              icon: Icons.check_rounded, onPressed: onYes),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => showNote(context,
                'In the finished app this tells your administrator and signs you out.'),
            child: const Text('This is not me')),
        ],
      );
}

class _Permissions extends StatefulWidget {
  const _Permissions({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_Permissions> createState() => _PermissionsState();
}

class _PermissionsState extends State<_Permissions> {
  static const _items = [
    (Icons.notifications_none_rounded, 'Notifications',
        'So you hear about a new task or a visit that is sent back.'),
    (Icons.place_outlined, 'Location',
        'To show you were at the site. Used only when you mark attendance or log a visit.'),
    (Icons.photo_camera_outlined, 'Camera', 'To take the photo for a visit.'),
  ];
  final _allowed = <int>{};

  @override
  Widget build(BuildContext context) {
    final all = _allowed.length == _items.length;
    return _StepLayout(
      body: [
        const Text('Three things the app needs', style: AppText.display),
        const SizedBox(height: 8),
        Text('Tap Allow on each one. You can change this later.',
            style: AppText.body.copyWith(fontSize: 17)),
        const SizedBox(height: 20),
        for (final (i, item) in _items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Row(children: [
                IconTile(item.$1,
                    tone: _allowed.contains(i) ? Tone.green : Tone.blue),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.$2, style: AppText.title),
                      const SizedBox(height: 2),
                      Text(item.$3, style: AppText.meta),
                    ]),
                ),
                const SizedBox(width: 8),
                _allowed.contains(i)
                    ? const SizedBox(
                        width: 64, height: 48,
                        child: Icon(Icons.check_circle_rounded,
                            color: AppColors.green, size: 28,
                            semanticLabel: 'Allowed'))
                    : TextButton(
                        onPressed: () => setState(() => _allowed.add(i)),
                        child: const Text('Allow')),
              ]),
            ),
          ),
      ],
      actions: [
        all
            ? PrimaryButton('Go to Home', amber: true, onPressed: widget.onDone)
            : OutlinedButton(
                onPressed: widget.onDone,
                child: const Text('Do this later')),
      ],
    );
  }
}
