import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../pictures.dart';
import '../accounts.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../screens/account_pages.dart';
import '../work.dart';
import '../theme.dart';
import '../widgets.dart';

/// First run: three short pages, "Is this you?", then the phone permissions,
/// each with its reason. Ends on Home, where the tour starts.
class IntroFlow extends StatefulWidget {
  const IntroFlow({super.key, required this.welcome, required this.onDone});
  final Welcome welcome;
  final VoidCallback onDone;
  @override
  State<IntroFlow> createState() => _IntroFlowState();
}

class _IntroFlowState extends State<IntroFlow> {
  final _pages = PageController();
  int _page = 0;

  /// The first three can be swiped and skipped. The rest need an answer.
  static const _pictures = 3;
  late final int _count = _pictures + 1 +
      [widget.welcome.identity, widget.welcome.terms, widget.welcome.password]
          .where((x) => x).length;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(page,
      duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  void _next() => _go(_page + 1);

  @override
  Widget build(BuildContext context) {
    final w = widget.welcome;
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
                count: _count,
                onBack: _page == 0 ? null : () => _go(_page - 1),
                onSkip: _page < _pictures ? () => _go(_pictures) : null,
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (p) => setState(() => _page = p),
                  // The later ones are answered with their buttons, not swiped.
                  physics: _page >= _pictures
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  children: [
                    _IntroPage(
                      picture: const _StarPicture(),
                      title: 'Your whole day, on one screen',
                      text: 'Open the app and see what needs you first: '
                          'tasks, meetings and people waiting for you.',
                      button: 'Next',
                      onPressed: _next,
                    ),
                    if (SampleScope.of(context).role.visits)
                      _IntroPage(
                        picture: const _VisitPicture(),
                        title: 'Every visit counts',
                        text: 'Take a photo at the site. The app adds the time '
                            'and place, and your GM can check it the same day.',
                        button: 'Next',
                        onPressed: _next,
                      )
                    else
                      _IntroPage(
                        picture: const _WorkPicture(),
                        title: 'One row, one job',
                        text: 'Each row says what it needs, and its button does it. '
                            'Late work is always at the top.',
                        button: 'Next',
                        onPressed: _next,
                      ),
                    _IntroPage(
                      picture: const _GuidePicture(),
                      title: 'Stuck? Help is one tap away',
                      text: 'Short guides show you each job step by step. '
                          'Look for Help at the top of the screen.',
                      button: 'Get started',
                      onPressed: _next,
                    ),
                    if (w.identity) _IsThisYou(w.employeeId, onYes: _next),
                    if (w.terms) _Terms(onYes: _next),
                    if (w.password) _OwnPassword(mustNow: w.overdue, onDone: _next),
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

/// The star of the app, with two small ones beside it.
class _StarPicture extends StatelessWidget {
  const _StarPicture();
  @override
  Widget build(BuildContext context) => const _Halo(
        child: SizedBox.square(
          dimension: 260,
          child: Stack(children: [
            Center(child: AnugatStar(size: 210, color: AppColors.navy)),
            Positioned(right: 18, top: 22, child: AnugatStar(size: 58, color: Colors.white)),
            Positioned(left: 24, bottom: 34, child: AnugatStar(size: 38, color: AppColors.blue)),
          ]),
        ));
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
            row(Icons.event_available_outlined, 'Book a visit', Tone.green),
            row(Icons.photo_camera_outlined, 'Log a visit', Tone.amber),
            row(Icons.request_quote_outlined, 'Share a quotation', Tone.blue),
          ]),
        ),
      ),
    );
  }
}

/// Small copies of real rows, for people who do not visit customers.
class _WorkPicture extends StatelessWidget {
  const _WorkPicture();
  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String title, String button, Tone tone) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              IconTile(icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: AppText.title)),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                      color: AppColors.navy, borderRadius: BorderRadius.circular(12)),
                  child: Text(button, style: AppText.button.copyWith(color: Colors.white))),
            ]),
          ),
        );
    return _Halo(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 290,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            row(Icons.schedule_rounded, 'A late task', 'Open', Tone.red),
            row(Icons.beach_access_outlined, 'Leave to decide', 'Look', Tone.amber),
            row(Icons.groups_outlined, 'Meeting at 4:30', 'See', Tone.blue),
          ]),
        ),
      ),
    );
  }
}

/// A step that has to reach the server before the next one.
mixin _Answers<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? wrong;
  Future<void> answer(Future<String?> Function(SampleModel) work, VoidCallback? then) async {
    setState(() {
      busy = true;
      wrong = null;
    });
    final said = await work(SampleScope.of(context));
    if (!mounted) return;
    setState(() {
      busy = false;
      wrong = said;
    });
    if (said == null) then?.call();
  }

  List<Widget> get problem => [
        if (wrong case final text?) Notice(Icons.error_outline_rounded, text, tone: Tone.red),
      ];
}

class _IsThisYou extends StatefulWidget {
  const _IsThisYou(this.employeeId, {required this.onYes});
  final String employeeId;
  final VoidCallback onYes;
  @override
  State<_IsThisYou> createState() => _IsThisYouState();
}

class _IsThisYouState extends State<_IsThisYou> with _Answers {
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return _StepLayout(
      body: [
        const Text('Is this you?', style: AppText.display),
        const SizedBox(height: 8),
        Text('Check your details before you go on.',
            style: AppText.body.copyWith(fontSize: 17)),
        const SizedBox(height: 24),
        AppCard(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            RoleAvatar(model.role, size: 104),
            const SizedBox(height: 16),
            Text(model.person, style: AppText.pageTitle, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text([
              if (!model.waitsForRole) model.role.label,
              if (model.place.isNotEmpty) model.place,
            ].join('\n'), style: AppText.body, textAlign: TextAlign.center),
            if (widget.employeeId.isNotEmpty) ...[
              const SizedBox(height: 16),
              StatusPill('Employee ID  ${widget.employeeId}',
                  icon: Icons.badge_outlined, tone: Tone.grey),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        ...problem,
      ],
      actions: [
        PrimaryButton('Yes, that is me',
            icon: Icons.check_rounded,
            onPressed: busy ? null : () => answer((m) => m.welcomeStep('identity'), widget.onYes)),
        const SizedBox(height: 4),
        TextButton(
            onPressed: busy ? null : _notMe, child: const Text('This is not me')),
      ],
    );
  }

  Future<void> _notMe() async {
    final sure = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        builder: (sheet) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Not you?', style: AppText.pageTitle),
                const SizedBox(height: 6),
                const Text('We tell your administrator that this account has the wrong '
                    'person, and sign you out.', style: AppText.body),
                const SizedBox(height: 16),
                PrimaryButton('Tell them and sign out',
                    onPressed: () => Navigator.of(sheet).pop(true)),
                const SizedBox(height: 4),
                TextButton(
                    onPressed: () => Navigator.of(sheet).pop(false), child: const Text('Go back')),
              ]),
            ));
    if (sure == true && mounted) await answer((m) => m.notMe(), null);
  }
}

class _Terms extends StatefulWidget {
  const _Terms({required this.onYes});
  final VoidCallback onYes;
  @override
  State<_Terms> createState() => _TermsState();
}

class _TermsState extends State<_Terms> with _Answers {
  bool _agreed = false;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return _StepLayout(
      body: [
        const Text('The rules, in short', style: AppText.display),
        const SizedBox(height: 16),
        RowGroup(indent: 66, children: const [
          CompactRow(
              leading: IconTile(Icons.person_outline_rounded, size: 40),
              title: 'Your account is yours', text: 'Never give your password to anybody.'),
          CompactRow(
              leading: IconTile(Icons.lock_outline_rounded, size: 40),
              title: 'Customer details stay here', text: 'Use them for work only.'),
          CompactRow(
              leading: IconTile(Icons.place_outlined, size: 40),
              title: 'What the app keeps',
              text: 'Your work, and the photo and place of each visit.'),
        ]),
        const SizedBox(height: 8),
        Wrap(children: [
          TextButton(
              onPressed: () => openLink(context, model.webPage('terms')),
              child: const Text('Read the terms')),
          TextButton(
              onPressed: () => openLink(context, model.webPage('privacy')),
              child: const Text('Read about privacy')),
        ]),
        CheckboxListTile(
            value: _agreed,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text('I have read the terms and I agree', style: AppText.row),
            onChanged: (v) => setState(() => _agreed = v!)),
        ...problem,
      ],
      actions: [
        PrimaryButton('Continue',
            onPressed: !_agreed || busy
                ? null
                : () => answer((m) => m.welcomeStep('terms'), widget.onYes)),
      ],
    );
  }
}

class _OwnPassword extends StatefulWidget {
  const _OwnPassword({required this.mustNow, required this.onDone});
  final bool mustNow;
  final VoidCallback onDone;
  @override
  State<_OwnPassword> createState() => _OwnPasswordState();
}

class _OwnPasswordState extends State<_OwnPassword> with _Answers {
  @override
  Widget build(BuildContext context) => _StepLayout(
        body: [
          const SizedBox(height: 12),
          const Text('Choose your own password', style: AppText.display),
          const SizedBox(height: 8),
          Text(
              widget.mustNow
                  ? 'The temporary one is too old now. Choose a new one to go on.'
                  : 'You still use the temporary one. Others may know it.',
              style: AppText.body.copyWith(fontSize: 17)),
          const SizedBox(height: 20),
          ChangePasswordForm(onDone: widget.onDone),
          ...problem,
        ],
        actions: [
          if (!widget.mustNow)
            TextButton(
                onPressed: busy
                    ? null
                    : () => answer((m) => m.welcomeStep('password-skipped'), widget.onDone),
                child: const Text('Do this later')),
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
  late final bool _visits = SampleScope.of(context).role.visits;
  late final _items = [
    (Icons.notifications_none_rounded, 'Notifications',
        'So you hear about new work straight away.'),
    if (_visits)
      (Icons.place_outlined, 'Location',
          'To show you were at the site. Used only when you log a visit.'),
    (Icons.photo_camera_outlined, 'Camera',
        _visits ? 'To take the photo for a visit.' : 'To take photos of your papers.'),
  ];
  final _allowed = <int>{};

  @override
  Widget build(BuildContext context) {
    final all = _allowed.length == _items.length;
    return _StepLayout(
      body: [
        Text('${_visits ? 'Three' : 'Two'} things the app needs', style: AppText.display),
        const SizedBox(height: 8),
        Text('Tap Allow on each one. You can change this later.',
            style: AppText.body.copyWith(fontSize: 17)),
        const SizedBox(height: 20),
        RowGroup(indent: 66, children: [
          for (final (i, item) in _items.indexed)
            CompactRow(
              leading: IconTile(item.$1,
                  size: 40, tone: _allowed.contains(i) ? Tone.green : Tone.blue),
              title: item.$2,
              text: item.$3,
              trailing: _allowed.contains(i)
                  ? const Padding(
                      padding: EdgeInsets.all(11),
                      child: Icon(Icons.check_circle_rounded,
                          color: AppColors.green,
                          size: 26,
                          semanticLabel: 'Allowed'))
                  : SmallButton('Allow',
                      onPressed: () async {
                        final yes = await SampleScope.of(context).allow(item.$2);
                        if (yes && mounted) setState(() => _allowed.add(i));
                      })),
        ]),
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
