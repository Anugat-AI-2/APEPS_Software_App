import 'package:flutter/material.dart';

import 'components.dart';
import 'onboarding/intro_flow.dart';
import 'onboarding/tour.dart';
import 'sample_data.dart';
import 'screens/calendar_tab.dart';
import 'screens/home_tab.dart';
import 'screens/sales_tab.dart';
import 'screens/tasks_tab.dart';
import 'theme.dart';
import 'widgets.dart';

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

/// The four tabs and the bar under them.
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
    final tasks = model.openTasks;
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
            child: IndexedStack(index: model.tab, children: [
              HomeTab(keys: _keys),
              const SalesTab(),
              const TasksTab(),
              const CalendarTab(),
            ]),
          ),
          bottomNavigationBar: FloatingBar(
            key: _bar,
            index: model.tab,
            onTap: model.openTab,
            items: [
              const NavItem(Icons.home_rounded, 'Home'),
              const NavItem(Icons.handshake_rounded, 'Sales'),
              NavItem(Icons.task_alt_rounded, 'Tasks', count: tasks),
              const NavItem(Icons.calendar_month_rounded, 'Calendar'),
            ],
          ),
        ),
        if (model.touring)
          Positioned.fill(
            child: TourOverlay(
              onDone: () => model.setTouring(false),
              stops: [
                TourStop(_keys.attendance, 'Start your day here',
                    'Tap "I am here" when you reach work. That marks your attendance.'),
                TourStop(_keys.nextVisit, 'Your next visit',
                    'Get directions, then log the visit while you are at the site.'),
                TourStop(_keys.needsYou, 'What is waiting for you',
                    'Each customer here needs one thing. The button does it.'),
                TourStop(_bar, 'Move around the app',
                    'Home, Sales, Tasks and Calendar are always at the bottom.'),
                TourStop(_keys.help, 'Stuck? Tap Help',
                    'Short guides for every job. You can see this tour again there.'),
              ],
            ),
          ),
      ]),
    );
  }
}
