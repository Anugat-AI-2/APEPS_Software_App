import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/compact.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/work.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Walks the sample screens the way a new person would. Layout overflow fails
/// the test, so each walk also checks that the screens fit.
void main() {
  // Without the real font every letter is a wide square and nothing fits.
  setUpAll(() async {
    final font = FontLoader('Figtree')
      ..addFont(rootBundle.load('assets/fonts/Figtree.ttf'));
    await font.load();
  });

  void phone(WidgetTester tester, Size size, double textScale) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String name) => tap(
      tester,
      find.descendant(
          of: find.byType(FloatingBar), matching: find.text(name)));

  Future<void> walk(WidgetTester tester) async {
    await tester.pumpWidget(const MobileSampleApp());
    await tester.pumpAndSettle();

    // First run and the tour.
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Yes, that is me'));
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.text('Allow'));
    }
    await tap(tester, find.text('Go to Home'));
    for (var i = 0; i < 4; i++) {
      expect(find.text('${i + 1} of 5'), findsWidgets);
      await tap(tester, find.text('Next'));
    }
    await tap(tester, find.text('Start my day'));

    // HR marks attendance; the person can only ask for leave.
    expect(find.text('HR marked you present'), findsOneWidget);
    await tap(tester, find.text('Apply leave'));
    await tap(tester, find.text('Ask for 1 day'));
    expect(find.textContaining('waiting for your manager'), findsOneWidget);

    // Log the next visit.
    await tap(tester, find.text('Log visit'));
    await tap(tester, find.text('Suresh Patel, Siltara, Raipur'));
    await tap(tester, find.text('Take photo'));
    await tap(tester, find.text('Use this photo'));
    await tap(tester, find.text('Wants a quotation'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Hot'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Send to my GM'));
    expect(find.text('Visit sent'), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(find.text('Sent to your GM'), findsOneWidget);
    expect(find.text('1 waiting'), findsOneWidget);

    // Share a quotation and book a visit from Sales.
    await tab(tester, 'Sales');
    await tap(tester, find.widgetWithText(ChoicePill, 'Final price'));
    await tap(tester, find.text('Share').hitTestable());
    await tap(tester, find.text('Share on WhatsApp'));
    await tap(tester, find.text('All'));
    await tester.enterText(find.byType(TextField), 'kelo');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Kelo Constructions').hitTestable());
    await tap(tester, find.text('Book visit').hitTestable());
    await tap(tester, find.text('2:00 pm'));
    await tap(tester, find.textContaining(RegExp('^Book .*2:00 pm')));
    expect(find.textContaining('Visit booked for'), findsWidgets);
    await tap(tester, find.byTooltip('Back'));

    // The booked visit is in the calendar.
    await tab(tester, 'Calendar');
    final tomorrow = DateTime.now()
        .toUtc()
        .add(const Duration(days: 1, hours: 5, minutes: 30));
    await tap(tester, find.text('${tomorrow.day}').hitTestable());
    expect(find.text('Visit Kelo Constructions'), findsOneWidget);

    // Finish every task.
    await tab(tester, 'Tasks');
    for (var i = 0; i < 4; i++) {
      await tap(tester, find.byTooltip('Mark as done'));
    }
    expect(find.text('You have finished everything'), findsOneWidget);

    // Find a guide and follow it.
    await tester.drag(find.byType(SingleChildScrollView).hitTestable().first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Help').hitTestable());
    await tester.enterText(find.byType(TextField).hitTestable(), 'photo');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Log a visit so it counts').hitTestable());
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.text('Next'));
    }
    await tap(tester, find.text('Take me there'));
    expect(find.text('HR marked you present'), findsOneWidget);
  }

  Future<void> viewAs(WidgetTester tester, AppRole role) async {
    await tab(tester, 'Home');
    await tap(tester, find.text('View as'));
    await tap(tester, find.text(role.about));
  }

  /// Opens every page of every role, and the sheet behind each first row.
  Future<void> roles(WidgetTester tester) async {
    await tester.pumpWidget(const MobileSampleApp(skipIntro: true));
    for (final role in AppRole.values) {
      await viewAs(tester, role);
      expect(find.textContaining(role.firstName), findsWidgets);
      for (final page in role.bar.skip(1)) {
        await tab(tester, page.label);
        if (find.byType(WorkRow).evaluate().isNotEmpty) {
          await tap(tester, find.byType(WorkRow));
          expect(find.byType(BottomSheet), findsOneWidget);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
        }
      }
      // On More: a page that is ready opens, one that is not says so.
      for (final page in role.moreOwn) {
        await tap(tester, find.widgetWithText(CompactRow, page.label));
        if (page.ready) {
          await tap(tester, find.byTooltip('Back'));
        } else {
          expect(find.textContaining('comes in the next samples'), findsOneWidget);
          ScaffoldMessenger.of(tester.element(find.byType(FloatingBar)))
              .removeCurrentSnackBar();
          await tester.pumpAndSettle();
        }
      }
      // The tour fits this role too.
      SampleScope.of(tester.element(find.byType(FloatingBar))).setTouring(true);
      await tester.pumpAndSettle();
      while (find.text('Start my day').evaluate().isEmpty) {
        await tap(tester, find.text('Next'));
      }
      await tap(tester, find.text('Start my day'));
    }
  }

  testWidgets('whole walk on a usual phone', (tester) async {
    phone(tester, const Size(412, 892), 1);
    await walk(tester);
  });

  testWidgets('whole walk on a small phone', (tester) async {
    phone(tester, const Size(320, 640), 1);
    await walk(tester);
  });

  testWidgets('whole walk with large text', (tester) async {
    phone(tester, const Size(360, 740), 1.6);
    await walk(tester);
  });

  testWidgets('undo brings a finished task back', (tester) async {
    phone(tester, const Size(412, 892), 1);
    await tester.pumpWidget(const MobileSampleApp(skipIntro: true));
    await tab(tester, 'Tasks');
    await tap(tester, find.byTooltip('Mark as done'));
    expect(find.text('3 to do'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('4 to do, 1 late'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('a usual phone', const Size(412, 892), 1.0),
    ('a small phone', const Size(320, 640), 1.0),
    ('large text', const Size(360, 740), 1.6),
  ]) {
    testWidgets('every role on $name', (tester) async {
      phone(tester, size, scale);
      await roles(tester);
    });
  }

  testWidgets('a visit and a quotation pass from role to role', (tester) async {
    phone(tester, const Size(412, 892), 1);
    await tester.pumpWidget(const MobileSampleApp(skipIntro: true));
    await tap(tester, find.text('Log visit'));
    await tap(tester, find.text('Suresh Patel, Siltara, Raipur'));
    for (final t in ['Take photo', 'Use this photo', 'Wants a quotation',
        'Next', 'Warm', 'Next', 'Send to my GM', 'Ask for the quotation',
        'Send to the desk']) {
      await tap(tester, find.text(t));
    }

    Future<void> decide(AppRole role, String page, String choice) async {
      await viewAs(tester, role);
      await tab(tester, page);
      await tap(tester, find.text('Mahanadi Infra'));
      await tap(tester, find.text(choice));
    }

    await decide(AppRole.coordinator, 'Quotations', 'Quotation is ready');
    await decide(AppRole.gmSales, 'Approvals', 'Yes, verify this visit');
    await decide(AppRole.hr, 'Approvals', 'Approve');

    await viewAs(tester, AppRole.salesManager);
    expect(find.text('Quotation is ready to share'), findsOneWidget);
    expect(find.textContaining('15 / 20'), findsOneWidget);
  });
}
