import 'package:flutter/material.dart';

import 'accounts.dart';
import 'components.dart';
import 'onboarding/intro_flow.dart';
import 'onboarding/tour.dart';
import 'roles.dart';
import 'sample_data.dart';
import 'screens/account_pages.dart';
import 'screens/admin_console.dart';
import 'screens/admin_people.dart';
import 'screens/list_pages.dart';
import 'screens/sales_more_pages.dart';
import 'screens/analytics_tab.dart';
import 'screens/attendance_tab.dart';
import 'screens/calendar_tab.dart';
import 'screens/home_tab.dart';
import 'screens/everyone_pages.dart';
import 'screens/help_page.dart';
import 'screens/lead_form_page.dart';
import 'screens/leave_pages.dart';
import 'screens/more_tab.dart';
import 'screens/payment_pages.dart';
import 'screens/quote_pages.dart';
import 'screens/sales_tab.dart';
import 'screens/tasks_tab.dart';
import 'screens/team_pages.dart';
import 'theme.dart';
import 'widgets.dart';
import 'work.dart';

class MobileSampleApp extends StatefulWidget {
  const MobileSampleApp({super.key, this.skipIntro = false, this.model});

  /// Null uses the made-up data.
  final SampleModel? model;
  final bool skipIntro;
  @override
  State<MobileSampleApp> createState() => _MobileSampleAppState();
}

class _MobileSampleAppState extends State<MobileSampleApp> {
  late final _model = widget.model ?? SampleModel();
  final _notes = GlobalKey<ScaffoldMessengerState>();
  late final _closeNotes = _CloseNotes(_notes);

  @override
  void initState() {
    super.initState();
    // With a server, the server knows who is new.
    if (!widget.skipIntro && !_model.isLive) {
      _model.welcome = const Welcome(identity: true, terms: true, employeeId: 'HG-0000');
    }
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SampleScope(
        model: _model,
        child: MaterialApp(
          title: 'APEPS',
          debugShowCheckedModeBanner: false,
          theme: buildMobileTheme(),
          scaffoldMessengerKey: _notes,
          navigatorObservers: [_closeNotes],
          builder: (context, child) => Stack(children: [
                child!,
                if (SampleScope.of(context).busy)
                  Positioned(
                      left: 0, right: 0, top: MediaQuery.paddingOf(context).top,
                      child: const LinearProgressIndicator(
                          minHeight: 3, color: AppColors.amber)),
              ]),
          home: const _Front(),
        ),
      );
}

/// The first thing to show: sign in, wait for a role, the welcome, or the app.
class _Front extends StatelessWidget {
  const _Front();
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context), accounts = model.accounts;
    return accounts != null && !accounts.signedIn
        ? SignInPage(accounts)
        : model.welcome != null
            ? IntroFlow(welcome: model.welcome!, onDone: model.finishWelcome)
            : model.waitsForRole
                ? const WaitingForRolePage()
                : const AppShell();
  }
}

/// A note from the last page must not sit on top of the next page's button.
class _CloseNotes extends NavigatorObserver {
  _CloseNotes(this.notes);
  final GlobalKey<ScaffoldMessengerState> notes;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      notes.currentState?.removeCurrentSnackBar();
}

/// The role's own four tabs, More, and the bar under them.
class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _keys = HomeTourKeys();
  final _bar = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final role = model.role;
    if (!model.ready) return const _Waiting();
    if (model.fromMessage case final m?) {
      model.fromMessage = null;
      // After this frame, so the page opens on top of the app.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) openAbout(context, '${m['eventType']}', m['subjectKind'], m['subjectId']);
      });
    }
    return PopScope(
      // Back from any tab goes to Home first, then leaves the app.
      canPop: model.tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) model.openTab(0);
      },
      child: Stack(children: [
        Scaffold(
          extendBody: true,
          body: PageBackground(
            // Pull down to load again.
            child: Column(children: [
              if (model.problem case final wrong?) _Old(wrong),
              Expanded(child: RefreshIndicator(
              notificationPredicate: (n) =>
                  model.isLive && n.metrics.axis == Axis.vertical,
              onRefresh: model.refresh,
              child: IndexedStack(
              key: ValueKey(role),
              index: model.tab,
              children: [
                for (final p in role.bar)
                  p == AppPage.home ? HomeTab(keys: _keys) : samplePage(context, p),
              ]),
            )),
            ]),
          ),
          bottomNavigationBar: FloatingBar(
            key: _bar,
            index: model.tab,
            onTap: model.openTab,
            items: [
              for (final p in role.bar)
                NavItem(p.icon, p.tab, line: p.line,
                    count: p == AppPage.tasks
                        ? model.openTasks
                        : model.waitingOn(p)),
            ],
          ),
        ),
        if (model.touring)
          Positioned.fill(
            child: TourOverlay(
              onDone: () => model.setTouring(false),
              stops: [
                if (role.isMarked)
                  TourStop(_keys.attendance, 'Your attendance',
                      'HR marks it for you. Check it here, and apply for leave.'),
                TourStop(_keys.today, 'Your day, in order',
                    role.visits
                        ? 'Visits, meetings and tasks. Tap Log while you are at the site.'
                        : 'Meetings and tasks, in the order they happen.'),
                if (role.visits ? model.needsYou.isNotEmpty : model.openWork.isNotEmpty)
                  TourStop(_keys.needsYou, 'What is waiting for you',
                      'Each row here needs one thing. The button does it.'),
                TourStop(_bar, 'Move around the app',
                    'Your main pages are always at the bottom. More has the rest.'),
                TourStop(_keys.help, 'Stuck? Tap Help',
                    'Short guides for every job. You can see this tour again there.'),
              ],
            ),
          ),
      ]),
    );
  }
}

/// Over pages that could not be loaded again.
class _Old extends StatelessWidget {
  const _Old(this.why);
  final String why;
  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.wash,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(children: [
              const Icon(Icons.cloud_off_rounded, size: 20, color: AppColors.red),
              const SizedBox(width: 10),
              Expanded(child: Text(why, style: AppText.meta)),
              TextButton(
                  onPressed: SampleScope.of(context).refresh,
                  child: const Text('Try again')),
            ]),
          ),
        ),
      );
}

/// Before the first answer from the server, or when there is none.
class _Waiting extends StatelessWidget {
  const _Waiting();
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context), wrong = model.problem;
    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const ViewAsStrip(),
              const Spacer(),
              if (wrong == null)
                const Center(child: CircularProgressIndicator())
              else ...[
                const Icon(Icons.cloud_off_rounded, size: 56, color: AppColors.inkMuted),
                const SizedBox(height: 14),
                Text(wrong, textAlign: TextAlign.center, style: AppText.section),
                const SizedBox(height: 18),
                PrimaryButton('Try again',
                    icon: Icons.refresh_rounded, onPressed: model.refresh),
                if (!model.canViewAs)
                  TextButton(onPressed: model.signOut, child: const Text('Sign out')),
              ],
              const Spacer(),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The page behind each menu entry.
Widget samplePage(BuildContext context, AppPage page) => switch (page) {
      AppPage.sales => const SalesTab(),
      AppPage.leads => const SalesTab(title: 'Leads'),
      AppPage.tasks => const TasksTab(),
      AppPage.calendar => const CalendarTab(),
      AppPage.quotations => const QuotationsTab(),
      AppPage.payments => const PaymentsTab(),
      AppPage.attendance => const AttendanceTab(),
      AppPage.analytics => const AnalyticsTab(),
      AppPage.more => const MoreTab(),
      AppPage.targets => TargetsPage(onHelp: () => openHelp(context)),
      AppPage.team => TeamPage(onHelp: () => openHelp(context)),
      AppPage.prices => PricesPage(onHelp: () => openHelp(context)),
      AppPage.paperwork => PaperworkPage(onHelp: () => openHelp(context)),
      AppPage.tenders => TendersPage(onHelp: () => openHelp(context)),
      AppPage.customers => CustomersPage(onHelp: () => openHelp(context)),
      AppPage.leave => LeavePage(onHelp: () => openHelp(context)),
      AppPage.directory => DirectoryPage(onHelp: () => openHelp(context)),
      AppPage.leaveRules => LeaveRulesPage(onHelp: () => openHelp(context)),
      AppPage.myPapers => MyPapersPage(onHelp: () => openHelp(context)),
      AppPage.notifications => NotificationsPage(onHelp: () => openHelp(context)),
      AppPage.assistant => AssistantPage(onHelp: () => openHelp(context)),
      AppPage.videos => VideosPage(onHelp: () => openHelp(context)),
      AppPage.people => PeoplePage(onHelp: () => openHelp(context)),
      AppPage.salesNumbers => SalesNumbersPage(onHelp: () => openHelp(context)),
      AppPage.salesSteps => SalesStepsPage(onHelp: () => openHelp(context)),
      AppPage.checkedVisits => CheckedVisitsPage(onHelp: () => openHelp(context)),
      AppPage.lists => ListsPage(onHelp: () => openHelp(context)),
      AppPage.reminders => RemindersPage(onHelp: () => openHelp(context)),
      AppPage.support => SupportPage(onHelp: () => openHelp(context)),
      AppPage.logins => LoginsPage(onHelp: () => openHelp(context)),
      AppPage.places => PlacesPage(onHelp: () => openHelp(context)),
      AppPage.roles => RolesPage(onHelp: () => openHelp(context)),
      AppPage.plan => PlanPage(onHelp: () => openHelp(context)),
      AppPage.helpDesk => HelpDeskPage(onHelp: () => openHelp(context)),
      AppPage.testRoom => TestRoomPage(onHelp: () => openHelp(context)),
      AppPage.releases => ReleasesPage(onHelp: () => openHelp(context)),
      AppPage.profile => ProfilePage(onHelp: () => openHelp(context)),
      _ => WorkPage(page, onHelp: () => openHelp(context)),
    };
