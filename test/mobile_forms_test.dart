// The fuller sales forms and the filters above the lists.
import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mobile_samples_helpers.dart';

void main() {
  setUpAll(loadFont);

  BuildContext bar(WidgetTester t) => t.element(find.byType(FloatingBar, skipOffstage: false));

  Future<SampleModel> start(WidgetTester t, AppRole role, [Size size = const Size(412, 892),
      double scale = 1]) async {
    phone(t, size, scale);
    await t.pumpWidget(const MobileSampleApp(skipIntro: true));
    final model = SampleScope.of(bar(t))..viewAs(role);
    await t.pumpAndSettle();
    return model;
  }

  Future<void> go(WidgetTester t, SampleModel m, AppPage page) async {
    openPage(bar(t), page);
    await t.pumpAndSettle();
  }

  Future<void> write(WidgetTester t, String label, String text) async {
    final box = find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
        matching: find.byType(TextField));
    await t.ensureVisible(box.first);
    await t.enterText(box.first, text);
    await t.pumpAndSettle();
  }

  for (final (name, size, scale) in phones) {
    testWidgets('a visit on any day and time, with a plan, on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      final lead = m.leads.firstWhere((l) => l.customer == 'Kelo Constructions');
      showBookVisit(bar(t), lead);
      await t.pumpAndSettle();
      await tap(t, find.text('Another day'));
      await tap(t, find.text('OK'));
      await tap(t, find.text('Another time'));
      await tap(t, find.text('OK'));
      await tap(t, find.text('Add a title, plan or note'));
      await write(t, 'What is the visit for?', 'Show the mixer');
      await write(t, 'Note for the team', 'Call before going');
      await tap(t, find.textContaining(RegExp('^Book .*11:00 am')));
      final e = m.events.last;
      expect((e.note, e.minutes), ('Show the mixer. Call before going', 11 * 60));
    });

    testWidgets('a visit says how many and at what price, on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      final lead = m.leads.first;
      LeadNeed.logVisit.run(bar(t), lead);
      await t.pumpAndSettle();
      for (final s in ['Take photo', 'Use this photo', 'Wants a quotation', 'Next', 'Hot']) {
        await tap(t, find.text(s));
      }
      await write(t, 'Name', '');
      expect(find.text('Write who you met'), findsOneWidget);
      await write(t, 'Name', 'A Person');
      await write(t, 'Phone number (optional)', '9876543210');
      await write(t, 'Which site?', 'Plant two');
      await write(t, 'Price they expect for one (optional)', '3500000');
      await tap(t, find.byIcon(Icons.add_circle_rounded));
      await tap(t, find.text('Next'));
      expect(find.text('Plant two'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(find.textContaining(RegExp('^3 .* at ₹35 lakh')), findsOneWidget);
      await tap(t, find.text('Send to my GM'));
      expect(find.text('Visit sent'), findsOneWidget);
    });

    testWidgets('a customer with all details, and the filters, on $name', (t) async {
      final m = await start(t, AppRole.coordinator, size, scale);
      await go(t, m, AppPage.customers);
      await tap(t, find.text('District'));
      await tap(t, find.text('Balod').last);
      expect(find.text('Tandula Mines'), findsOneWidget);
      expect(find.text('Arpa Aggregates'), findsNothing);
      await tap(t, find.text('Clear'));
      await tap(t, find.text('Money spent'));
      await tap(t, find.text('₹1 Cr to ₹5 Cr').last);
      expect(find.text('Arpa Aggregates'), findsOneWidget);
      await tap(t, find.text('Clear'));
      await tap(t, find.text('Add a customer').hitTestable());
      await write(t, 'Company name', 'Test Roads');
      await write(t, 'Email', 'wrong');
      expect(find.text('Write it like name@company.com.'), findsOneWidget);
      await write(t, 'Email', 'a@test.in');
      await write(t, 'Full address', 'Main road');
      await tap(t, find.text('Kind of work'));
      await tap(t, find.text('MINING'));
      await write(t, 'Order value in crore', '12.5');
      await tap(t, find.text('Date of the order'));
      await tap(t, find.text('OK'));
      await write(t, 'Length in km', '24.7');
      await tap(t, find.text('Save customer'));
      final c = rowsOf(await m.store.get('/sales/customer-directory')).last;
      expect(c, containsPair('orderValueCr', 12.5));
      expect(c, containsPair('totalKm', 24.7));
      expect(c, containsPair('orderDate', isoDay(SampleModel.today)));
      expect(c, containsPair('project', 'MINING'));
      await tap(t, find.text('Test Roads'));
      expect(find.text('₹12.50 Cr'), findsOneWidget);
      expect(find.text('a@test.in'), findsOneWidget);
    });
  }

  testWidgets('leads by size, and the lost ones', (t) async {
    final m = await start(t, AppRole.salesManager);
    await go(t, m, AppPage.sales);
    await tap(t, find.text('Order size'));
    await tap(t, find.text('₹25 lakh to ₹1 Cr').last);
    expect(find.text('Mahanadi Infra'), findsOneWidget);
    expect(find.text('Arpa Aggregates'), findsNothing);
    await tap(t, find.text('Clear'));
    final gone = m.leads.last;
    await m.loseLead(gone, 'Price was too high');
    await t.pumpAndSettle();
    expect(find.text(gone.customer), findsNothing);
    await tap(t, find.text('Lost'));
    expect(find.text(gone.customer), findsOneWidget);
    await tap(t, find.text(gone.customer));
    expect(find.text('Lost: Price was too high'), findsOneWidget);
    expect(find.text('Book visit'), findsNothing);
    expect(find.text('We lost this one'), findsNothing);
  });

  testWidgets('tenders by size', (t) async {
    final m = await start(t, AppRole.coordinator);
    await go(t, m, AppPage.tenders);
    await tap(t, find.text('Order size'));
    await tap(t, find.text('₹25 to 50 Cr').last);
    expect(find.text('Dhamtari Road Builders'), findsOneWidget);
    expect(find.text('Kanker Infra'), findsNothing);
  });

  testWidgets('a price and GST that start later do not count yet', (t) async {
    final m = await start(t, AppRole.gmSales);
    final later = isoDay(SampleModel.inDays(9));
    await m.store.post('/sales/gst-rates',
        {'ratePercent': 28, 'validFrom': later, 'reason': 'New rule', 'category': null});
    await m.store.post('/sales/gst-rates', {'ratePercent': 5,
        'validFrom': isoDay(SampleModel.today), 'reason': 'Own rate', 'category': 'Drill rig'});
    await go(t, m, AppPage.prices);
    expect(find.text('GST is 18%'), findsOneWidget);
    await tap(t, find.text('GST is 18%'));
    expect(find.text('5%, only Drill rig'), findsOneWidget);
    expect(find.textContaining('starts '), findsOneWidget);
  });

  testWidgets('the plan for seven months', (t) async {
    final m = await start(t, AppRole.gmSales);
    await go(t, m, AppPage.team);
    await tap(t, find.text('Plan for 7 months'));
    expect(find.text('Whole team'), findsOneWidget);
    expect(find.text('35 in all'), findsWidgets);
  });
}
