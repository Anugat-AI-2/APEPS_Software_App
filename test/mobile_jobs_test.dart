import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/jobs.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mobile_samples_helpers.dart';

/// Does each role's main job from start to end.
void main() {
  setUpAll(loadFont);

  test('money reads the Indian way', () {
    expect(rupees(500), '₹500');
    expect(rupees(3700000), '₹37,00,000');
    expect(rupees(240000000), '₹24,00,00,000');
    expect(shortRupees(3700000), '₹37 lakh');
    expect(shortRupees(5050000), '₹50.5 lakh');
    expect(shortRupees(24000000), '₹2.40 Cr');
  });

  test('a quotation adds GST, then TCS on the amount with GST', () {
    final q = Quote(
        customer: 'A', askedBy: 'B', asked: 'today', site: '',
        lines: [QuoteLine('Excavator', 2, 1000000)]);
    expect(q.subtotal, 2000000);
    expect(q.gstAmount, 360000);
    expect(q.tcsAmount, 23600);
    expect(q.total, 2383600);
  });

  for (final (name, size, scale) in phones) {
    Future<SampleModel> start(WidgetTester tester, AppRole role, String page) async {
      phone(tester, size, scale);
      await tester.pumpWidget(const MobileSampleApp(skipIntro: true));
      await viewAs(tester, role);
      await tab(tester, page);
      return SampleScope.of(tester.element(find.byType(Scaffold).first));
    }

    testWidgets('Coordinator prepares a quotation on $name', (tester) async {
      final model = await start(tester, AppRole.coordinator, 'Quotations');
      await tap(tester, find.text('Hasdeo Earthmovers'));
      await tap(tester, find.text('Save quotation'));
      // The missing PAN is named, and its box is open.
      expect(find.text('PAN is missing'), findsWidgets);
      expect(model.quotes.first.status, QuoteStatus.asked);
      await tester.enterText(find.byType(TextField).last, 'aaaaa0000a');
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('One more'));
      await tap(tester, find.text('Tax and insurance'));
      await tap(tester, find.text('Extra'));
      await tap(tester, find.text('Delivery and registration'));
      await tap(tester, find.text('Add another machine'));
      await tap(tester, find.text('Drill rig'));
      await tap(tester, find.byTooltip('Remove'));
      await tap(tester, find.text('In the price'));
      await tap(tester, find.text('Save quotation'));
      expect(find.text('Add the quotation PDF'), findsWidgets);
      await tap(tester, find.text('Add the quotation PDF').first);
      await tap(tester, find.text('Save quotation'));
      final q = model.quotes.first;
      expect(q.status, QuoteStatus.ready);
      expect(q.pan, 'AAAAA0000A');
      expect(q.machines, '2 excavators');
      await tap(tester, find.textContaining('Ready to share'));
      await tap(tester, find.text('Hasdeo Earthmovers'));
      expect(find.text(rupees(q.total)), findsOneWidget);
    });

    testWidgets('GM checks visits one after another on $name', (tester) async {
      final model = await start(tester, AppRole.gmSales, 'Approvals');
      await tap(tester, find.text('Hasdeo Earthmovers'));
      expect(find.text('1 of 2'), findsOneWidget);
      await tap(tester, find.text('Yes, verify this visit'));
      expect(find.text('2 of 2'), findsOneWidget);
      expect(find.textContaining('32 km away'), findsOneWidget);
      await tap(tester, find.text('Send it back'));
      await tap(tester, find.text('Wrong place'));
      await tap(tester, find.widgetWithText(FilledButton, 'Send it back'));
      expect(find.text('Done today'), findsOneWidget);
      expect(model.waitingOn(AppPage.approvals), 3);
      // The bank's order is the GM's to check, and it closes the deal.
      expect(model.withBank, hasLength(1));
      await tap(tester, find.text('Arpa Aggregates'));
      // The GM can look at the bank's paper before saying yes.
      await tap(tester, find.text('Open the PDF'));
      expect(find.textContaining('no PDF to open'), findsOneWidget);
      await tap(tester, find.text('OK'));
      await tap(tester, find.widgetWithText(FilledButton, 'Approve'));
      expect(model.withBank, isEmpty);
      expect(model.waitingOn(AppPage.approvals), 2);
    });

    testWidgets('Finance records money on $name', (tester) async {
      final model = await start(tester, AppRole.finance, 'Payments');
      await tap(tester, find.text('Tandula Mines'));
      await tap(tester, find.text('The advance has arrived'));
      expect(find.text('Copy it from the bank statement'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(1), 'UTR 1234');
      await tap(tester, find.text('The advance has arrived'));
      expect(find.text('₹20 lakh received, ₹1.12 Cr still due'), findsOneWidget);
      await tap(tester, find.textContaining('Money due'));
      await tap(tester, find.text('Kanker Infra'));
      // More than is due is refused.
      await tester.enterText(find.byType(TextField).first, '1300000');
      await tester.enterText(find.byType(TextField).at(1), 'UTR 5678');
      await tap(tester, find.text('Record this payment'));
      expect(find.text('Only ₹12,00,000 is still due'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '1200000');
      await tap(tester, find.text('Record this payment'));
      expect(find.text('Paid in full'), findsOneWidget);
      await tap(tester, find.text('Shabari Roads'));
      await tap(tester, find.text('Not received yet'));
      await tap(tester, find.text('Nothing in the bank'));
      await tap(tester, find.text('Tell Rajat'));
      expect(model.deals.last.received, 2500000);
      expect(find.text('All clear'), findsOneWidget);
    });

    testWidgets('HR marks the team on $name', (tester) async {
      final model = await start(tester, AppRole.hr, 'Attendance');
      // On a Sunday the page opens on Saturday, which is already marked.
      final today = !SampleModel.isDayOff(SampleModel.today);
      if (today) {
        await tap(tester, find.text('Mark the other 6 present'));
      }
      await tester.enterText(find.byType(TextField), 'farah');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Farah Ali'));
      await tap(tester, find.text('Sick leave'));
      await tap(tester, find.textContaining(RegExp(r'^Save \d mark')));
      expect(model.markOn(today ? 0 : 1, 'Farah Ali'), DayMark.sick);
      expect(model.waitingOn(AppPage.attendance), 0);
      await tap(tester, find.byTooltip('Day before'));
    });

    testWidgets('HR checks joining papers on $name', (tester) async {
      final model = await start(tester, AppRole.hr, 'Approvals');
      await tap(tester, find.text('Anjali Rathore'));
      for (final p in ['Photo', 'Marksheet', 'Aadhaar']) {
        await tap(tester, find.byTooltip('Approve $p'));
      }
      await tap(tester, find.byTooltip('Send back PAN'));
      await tap(tester, find.text('Not clear'));
      await tap(tester, find.widgetWithText(FilledButton, 'Send it back'));
      await tap(tester, find.text('Finish, send 1 back'));
      expect(model.workOn(AppPage.approvals).last.result, '1 sent back');
    });

    testWidgets('CEO reads the numbers on $name', (tester) async {
      await start(tester, AppRole.ceo, 'Analytics');
      expect(find.text('₹9.2 Cr'), findsWidgets);
      await tap(tester, find.text('This year'));
      expect(find.text('₹88.4 Cr'), findsOneWidget);
    });
  }
}
