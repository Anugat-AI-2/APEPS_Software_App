import 'package:flutter/material.dart';

import '../blobs.dart';
import '../accounts.dart';
import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'help_page.dart';
import 'sales_more_pages.dart';

enum _Step { signIn, firstPassword, email, code }

/// Sign in, choose the first password, or get back in with a code by email.
class SignInPage extends StatefulWidget {
  const SignInPage(this.accounts, {super.key});
  final Accounts accounts;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _email = TextEditingController(), _password = TextEditingController(),
      _code = TextEditingController(), _next = TextEditingController();
  _Step _step = _Step.signIn;
  bool _busy = false;
  String? _wrong, _good;

  @override
  void dispose() {
    for (final c in [_email, _password, _code, _next]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _who => _email.text.trim().toLowerCase();

  void _to(_Step step, {String? good}) => setState(() {
        _step = step;
        _wrong = null;
        _good = good;
      });

  Future<void> _go() async {
    final model = SampleScope.of(context), accounts = widget.accounts;
    if (_step != _Step.firstPassword && !_who.contains('@')) {
      return setState(() => _wrong = 'Write your work email.');
    }
    if (_step == _Step.firstPassword || _step == _Step.code) {
      final easy = passwordProblem(_next.text);
      if (easy != null) return setState(() => _wrong = easy);
    }
    if (_step == _Step.code && _code.text.trim().isEmpty) {
      return setState(() => _wrong = 'Write the code from the email.');
    }
    if (_step == _Step.signIn && _password.text.isEmpty) {
      return setState(() => _wrong = 'Write your password.');
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _wrong = _good = null;
    });
    try {
      switch (_step) {
        case _Step.signIn:
          if (!await accounts.signIn(_who, _password.text)) {
            return _to(_Step.firstPassword);
          }
          model.signedInNow();
        case _Step.firstPassword:
          await accounts.firstPassword(_next.text);
          model.signedInNow();
        case _Step.email:
          await accounts.sendCode(_who);
          _to(_Step.code, good: 'We sent a code to $_who. It can take a minute.');
        case _Step.code:
          await accounts.newPassword(_who, _code.text.trim(), _next.text);
          _password.clear();
          _next.clear();
          _code.clear();
          _to(_Step.signIn, good: 'Your password is changed. Sign in with the new one.');
      }
    } on ApiProblem catch (e) {
      if (mounted) setState(() => _wrong = e.text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, text, button) = switch (_step) {
      _Step.signIn => ('Sign in', 'Use the same email and password as on the website.', 'Sign in'),
      _Step.firstPassword => ('Choose your password',
          'You signed in with a temporary one. Choose one only you know.', 'Save and go on'),
      _Step.email => ('Forgot your password?', 'We send a code to your work email.', 'Send the code'),
      _Step.code => ('Choose a new password', 'Write the code from the email first.', 'Save new password'),
    };
    final choosing = _step == _Step.firstPassword || _step == _Step.code;
    return PopScope(
      canPop: _step == _Step.signIn,
      onPopInvokedWithResult: (did, _) {
        if (!did) _to(_Step.signIn);
      },
      child: Scaffold(
        body: PageBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: AutofillGroup(
                  child: Parts([
                    HeroCard('', '',
                        below: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset('assets/icon.png', height: 56, semanticLabel: 'APEPS')),
                          const SizedBox(height: 44),
                          Text(title, style: AppText.display.copyWith(color: Colors.white)),
                          const SizedBox(height: 4),
                          Text(text, style: AppText.body.copyWith(color: Colors.white)),
                        ])),
                    const SizedBox(height: 20),
                    if (_good case final good?)
                      Notice(Icons.check_circle_outline_rounded, good, tone: Tone.green),
                    if (_wrong case final wrong?)
                      Semantics(
                          liveRegion: true,
                          child: Notice(Icons.error_outline_rounded, wrong, tone: Tone.red)),
                    if (_step == _Step.signIn || _step == _Step.email)
                      LabelField('Work email', _email, email: true),
                    if (_step == _Step.signIn) PasswordField('Password', _password),
                    if (_step == _Step.code) LabelField('Code from the email', _code, number: true),
                    if (choosing) ...[
                      PasswordField('New password', _next, isNew: true,
                          onChanged: () => setState(() {})),
                      PasswordRules(_next.text),
                    ],
                    const SizedBox(height: 8),
                    PrimaryButton(_busy ? 'One moment...' : button, onPressed: _busy ? null : _go),
                    const SizedBox(height: 6),
                    switch (_step) {
                      _Step.signIn => TextButton(
                          onPressed: () => _to(_Step.email), child: const Text('Forgot password')),
                      _ => TextButton(
                          onPressed: () => _to(_Step.signIn), child: const Text('Back to sign in')),
                    },
                    if (_step == _Step.signIn)
                      const Text('No account? Ask HR to add you.',
                          style: AppText.meta, textAlign: TextAlign.center),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ticks each rule while the person types.
class PasswordRules extends StatelessWidget {
  const PasswordRules(this.password, {super.key});
  final String password;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: Parts([
          for (final (rule, met) in [
            ('8 characters or more', password.length >= 8),
            ('A capital and a small letter',
                password.contains(RegExp('[A-Z]')) && password.contains(RegExp('[a-z]'))),
            ('A number', password.contains(RegExp('[0-9]'))),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Icon(met ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: 18, semanticLabel: met ? 'Done' : 'Not yet',
                    color: met ? AppColors.green : AppColors.inkMuted),
                const SizedBox(width: 8),
                Expanded(child: Text(rule, style: AppText.meta)),
              ]),
            ),
        ]),
      );
}

/// Signed in, with nothing to do until an administrator gives a role.
class WaitingForRolePage extends StatelessWidget {
  const WaitingForRolePage({super.key});
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Parts([
                      const Center(child: AnugatStar(size: 96, color: AppColors.marigold)),
                      const SizedBox(height: 24),
                      Text('Hello, ${model.person.split(' ').first}',
                          style: AppText.display, textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      Text('Your account is ready. Your administrator still has to say what '
                          'your job is. The app opens after that.',
                          style: AppText.body.copyWith(fontSize: 17),
                          textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              ),
              PrimaryButton('Check again', icon: Icons.refresh_rounded,
                  onPressed: model.busy ? null : () async {
                    await model.refresh();
                    if (context.mounted && model.waitsForRole) {
                      showNote(context, model.problem ?? 'Not yet. Try again later.');
                    }
                  }),
              const SizedBox(height: 4),
              TextButton(onPressed: model.signOut, child: const Text('Sign out')),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Your details, password, the rules and signing out.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.onHelp});
  final VoidCallback onHelp;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return CompactPage(title: 'Profile', subtitle: 'Your details', onHelp: onHelp, children: [
      Loaded(
          load: (s) async {
            final me = await s.get('/auth/me') as Json;
            if (me['managerId'] != null) {
              try {
                final org = await s.get('/org');
                me['managerName'] = rowsOf(org['people'])
                    .where((p) => p['id'] == me['managerId']).firstOrNull?['name'];
              } on ApiProblem {
                // The page is just as useful without it.
              }
            }
            return me;
          },
          builder: (context, me) {
            final jobs = rowsOf(me['memberships']);
            return Parts([
              HeroCard('', '${me['name']}',
                  leading: Semantics(
                      button: true,
                      label: 'Change picture',
                      child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _changePicture(context),
                          child: RoleAvatar(model.role, size: 64))),
                  note: [
                    for (final j in jobs) '${j['roleLabel']}',
                    if (jobs.isEmpty) roleName('${me['role']}'),
                  ].toSet().join(', ')),
              Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      onPressed: () => _changePicture(context),
                      icon: const Icon(Icons.face_rounded, size: 18),
                      label: const Text('Change picture'))),
              const SizedBox(height: 4),
              FactGrid([
                ('Employee ID', textOf(me['employeeId'])),
                ('Works at', {for (final j in jobs) if (j['unitName'] != null) '${j['unitName']}'}.join(', ')),
                ('Place', textOf(me['location'])),
                ('Reports to', textOf(me['managerName'])),
                ('Phone', textOf(me['phone'])),
                ('Email', textOf(me['email'])),
              ]),
              const Padding(
                  padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text('Something wrong here? Ask HR to change it.', style: AppText.meta)),
            ]);
          }),
      const GroupTitle('This app'),
      RowGroup(indent: 66, children: [
        if (model.accounts != null)
          LinkRow(Icons.lock_outline_rounded, 'Change password', 'You need the one you use now',
              onTap: () => open(context, const ChangePasswordPage())),
        LinkRow(Icons.explore_outlined, 'Show me around again', 'Replays the tour of the app',
            onTap: () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          model.setTouring(true);
        }),
        LinkRow(Icons.gavel_rounded, 'Terms of use', 'Opens the website',
            onTap: () => openLink(context, model.webPage('terms'))),
        LinkRow(Icons.support_agent_rounded, 'Contact support', 'Help, or delete your account',
            onTap: () => open(context, SupportPage(onHelp: () => openHelp(context)))),
        LinkRow(Icons.privacy_tip_outlined, 'Privacy', 'What we keep about you',
            onTap: () => openLink(context, model.webPage('privacy'))),
        if (model.accounts != null)
          LinkRow(Icons.logout_rounded, 'Sign out', 'On this phone only', tone: Tone.red,
              onTap: () => _signOut(context)),
      ]),
    ]);
  }

  Future<void> _changePicture(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) {
        final model = SampleScope.of(context);
        void choose(int? picture) {
          model.choosePicture(picture);
          Navigator.of(sheet).pop();
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Parts([
            const Text('Choose your picture', style: AppText.pageTitle),
            const Text('Only you see it, on this phone.', style: AppText.body),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 5,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < PersonAvatar.count; i++)
                  Semantics(
                    button: true,
                    selected: model.picture == i,
                    label: 'Picture ${i + 1}',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => choose(i),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                width: 3,
                                color: model.picture == i ? AppColors.blue : Colors.transparent)),
                        child: PersonAvatar(picture: i)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: () => choose(null), child: const Text('Use my first picture')),
          ]),
        );
      });

  Future<void> _signOut(BuildContext context) async {
    final yes = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        builder: (sheet) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Parts([
                const Text('Sign out?', style: AppText.pageTitle),
                const SizedBox(height: 6),
                const Text('You need your email and password to come back.', style: AppText.body),
                const SizedBox(height: 16),
                PrimaryButton('Sign out', onPressed: () => Navigator.of(sheet).pop(true)),
                TextButton(
                    onPressed: () => Navigator.of(sheet).pop(false), child: const Text('Stay')),
              ]),
            ));
    if (yes != true || !context.mounted) return;
    final model = SampleScope.of(context);
    Navigator.of(context).popUntil((r) => r.isFirst);
    await model.signOut();
  }
}

class ChangePasswordPage extends StatelessWidget {
  const ChangePasswordPage({super.key});
  @override
  Widget build(BuildContext context) => JobPage(
        title: 'Change password',
        actions: const [],
        children: [
          ChangePasswordForm(onDone: () {
            final pages = Navigator.of(context)..pop();
            showNote(pages.context, 'Your password is changed');
          }),
        ],
      );
}

/// The password now and a new one. Also a step of the welcome.
class ChangePasswordForm extends StatefulWidget {
  const ChangePasswordForm({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<ChangePasswordForm> createState() => _ChangePasswordFormState();
}

class _ChangePasswordFormState extends State<ChangePasswordForm> {
  final _now = TextEditingController(), _next = TextEditingController();
  bool _busy = false;
  String? _wrong;

  @override
  void dispose() {
    _now.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final wrong = await SampleScope.of(context).changePassword(_now.text, _next.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = wrong;
    });
    if (wrong == null) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    void again() => setState(() {});
    final ready = _now.text.isNotEmpty && passwordProblem(_next.text) == null;
    return Parts([
      if (_wrong case final wrong?) Notice(Icons.error_outline_rounded, wrong, tone: Tone.red),
      PasswordField('Password you use now', _now, onChanged: again),
      PasswordField('New password', _next, isNew: true, onChanged: again),
      PasswordRules(_next.text),
      const SizedBox(height: 6),
      PrimaryButton(_busy ? 'One moment...' : 'Save new password',
          onPressed: ready && !_busy ? _save : null),
    ]);
  }
}
