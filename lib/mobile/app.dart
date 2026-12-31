import 'package:flutter/material.dart';

import 'components.dart';
import 'onboarding/intro_flow.dart';
import 'onboarding/tour.dart';
import 'roles.dart';
import 'sample_data.dart';
import 'screens/analytics_tab.dart';
import 'screens/attendance_tab.dart';
import 'screens/calendar_tab.dart';
import 'screens/home_tab.dart';
import 'screens/help_page.dart';
import 'screens/more_tab.dart';
import 'screens/payment_pages.dart';
import 'screens/quote_pages.dart';
import 'screens/sales_tab.dart';
import 'screens/tasks_tab.dart';
import 'theme.dart';
import 'widgets.dart';
import 'work.dart';

class MobileSampleApp extends StatefulWidget {
  const MobileSampleApp({super.key, this.skipIntro = false});
  final bool skipIntro;
  @override
  State<MobileSampleApp> createState() => _MobileSampleAppState();
}

class _MobileSampleAppState extends State<MobileSampleApp> {
  final _model = SampleModel();
  final _notes = GlobalKey<ScaffoldMessengerState>();
  late final _closeNotes = _CloseNotes(_notes);
  late bool _intro = !widget.skipIntro;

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
          home: _intro
              ? IntroFlow(onDone: () {
                  _model.setTouring(true);
                  setState(() => _intro = false);
                })
              : const AppShell(),
        ),
      );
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
            child: IndexedStack(
              key: ValueKey(role),
              index: model.tab,
              children: [
                for (final p in role.bar)
                  p == AppPage.home ? HomeTab(keys: _keys) : samplePage(context, p),
              ]),
          ),
          bottomNavigationBar: FloatingBar(
            key: _bar,
            index: model.tab,
            onTap: model.openTab,
            items: [
              for (final p in role.bar)
                NavItem(p.icon, p.label,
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
      _ => WorkPage(page, onHelp: () => openHelp(context)),
    };
