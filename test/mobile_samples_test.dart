import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/components.dart';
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

    // Attendance.
    await tap(tester, find.text('I am here'));
    expect(find.textContaining('You came in at'), findsOneWidget);

    // Log the next visit.
    await tap(tester, find.text('Log visit'));
    await tap(tester, find.text('Suresh Patel, Siltara, Raipur'));
    await tap(tester, find.text('Take photo'));
    await tap(tester, find.text('Use this photo'));
    await tap(tester, find.text('Wants a quotation'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Send to my GM'));
    expect(find.text('Visit sent'), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(find.text('Sent to your GM'), findsOneWidget);
    expect(find.text('1 waiting'), findsOneWidget);

    // Share a quotation and book a visit from Sales.
    await tab(tester, 'Sales');
    await tap(tester, find.text('Quotation').hitTestable());
    await tap(tester, find.text('Share quotation').hitTestable());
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
    expect(find.textContaining('You came in at'), findsOneWidget);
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
}
