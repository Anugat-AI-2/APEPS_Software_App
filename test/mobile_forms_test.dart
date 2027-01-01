// The fuller sales forms and the filters above the lists.
import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/kit.dart' show blankSheet, open;
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/live/device.dart' show PhoneVoice;
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/sample_store.dart';
import 'package:apeps/mobile/screens/list_pages.dart';
import 'package:apeps/mobile/store.dart';
import 'package:apeps/mobile/work.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mobile_samples_helpers.dart';

void main() {
  test('a long answer is read in parts, and nothing is lost', () {
    final long = List.filled(400, 'The visit is on Monday.').join(' ');
    final parts = PhoneVoice.parts(long);
    expect(parts.every((p) => p.length <= 3000 && p.endsWith('.')), isTrue);
    expect(parts.join(' '), long);
    expect(PhoneVoice.parts('a' * 7000).join(), 'a' * 7000);
    expect(PhoneVoice.parts('  '), isEmpty);
  });

  test('a blank sheet has the names on its first line', () async {
    expect(String.fromCharCodes(await blankSheet('Model, Category')(SampleStore(SampleModel()))),
        'Model,Category\n');
  });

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
    testWidgets('a task with a priority and a customer, then changed, on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, m, AppPage.tasks);
      await tap(t, find.text('New task'));
      await write(t, 'What needs doing?', 'Call the bank');
      await tap(t, find.text('Urgent'));
      await tap(t, find.text('Tomorrow'));
      await write(t, 'For which customer? (optional)', 'Kelo Constructions');
      await write(t, 'More details (optional)', 'Ask about the loan');
      await tap(t, find.text('Save task'));
      final made = m.tasks.last;
      expect((made.title, made.priority, made.customer), ('Call the bank', 'Urgent', 'Kelo Constructions'));
      await tap(t, find.text('Call the bank'));
      expect(find.text('Ask about the loan'), findsOneWidget);
      expect(find.textContaining('[Urgent]'), findsNothing);
      await tap(t, find.text('Change this task'));
      await write(t, 'What needs doing?', 'Visit the bank');
      await tap(t, find.text('Low'));
      await tap(t, find.text('No date'));
      await tap(t, find.text('Save the changes'));
      expect(find.text('Visit the bank'), findsOneWidget);
      final now = m.tasks.last;
      expect((now.title, now.priority, now.due), ('Visit the bank', 'Low', 'No date'));
    });

    testWidgets('work given to others, with search and filters, on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, m, AppPage.tasks);
      expect(find.text('Everyone'), findsNothing);
      await tap(t, find.text('I gave'));
      expect(find.text('Collect the signed papers'), findsOneWidget);
      await tap(t, find.text('Priority'));
      await tap(t, find.text('Urgent').last);
      expect(find.text('Send machine photos to Mahanadi Infra'), findsOneWidget);
      expect(find.text('Collect the signed papers'), findsNothing);
      await tap(t, find.text('Clear'));
      await t.enterText(find.byType(TextField).first, 'shabari');
      await t.pumpAndSettle();
      expect(find.text('Send the invoice to Shabari Roads'), findsOneWidget);
      expect(find.text('Collect the signed papers'), findsNothing);
      await tap(t, find.text('Send the invoice to Shabari Roads'));
      await tap(t, find.text('It will be late'));
      await tap(t, find.text('Papers are not ready'));
      await tap(t, find.text('When will it be ready?'));
      await tap(t, find.text('OK'));
      await tap(t, find.text('Save'));
      expect(find.text('Delayed'), findsWidgets);
      expect(find.textContaining('New date:'), findsOneWidget);
    });

    testWidgets('a booked visit moves to another day, on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      final old = m.events.firstWhere((e) => e.lead != null && !e.done), lead = old.lead!;
      openCustomer(bar(t), lead);
      await t.pumpAndSettle();
      await tap(t, find.widgetWithText(TextButton, 'Change'));
      await tap(t, find.text('Move to another day'));
      expect(find.text('Move this visit'), findsOneWidget);
      await tap(t, find.text('Tomorrow'));
      await tap(t, find.text('5:00 pm'));
      await tap(t, find.textContaining('Move to '));
      final now = m.events.where((e) => e.lead == lead && !e.done).toList();
      expect(now.length, 1);
      expect((now.first.day, now.first.minutes), (SampleModel.inDays(1), 17 * 60));
    });

    testWidgets('the GM asks for a visit instead of booking it, on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      openCustomer(bar(t), m.leads.firstWhere((l) => l.need == LeadNeed.bookVisit));
      await t.pumpAndSettle();
      await tap(t, find.textContaining('to book the visit'));
      expect(find.textContaining('Asked '), findsOneWidget);
      final gave = rowsOf(await m.store.get('/tasks?view=assigned_by_me'));
      expect('${gave.first['title']}', startsWith('Schedule the visit: '));
    });

    testWidgets('all clear leave gets one yes on $name', (t) async {
      final m = await start(t, AppRole.ceo, size, scale);
      await go(t, m, AppPage.approvals);
      await tap(t, find.text('Yes to all 2'));
      await tap(t, find.text('Yes to all'));
      expect(find.text('2 approved'), findsOneWidget);
      expect(m.waitingOn(AppPage.approvals), 0);
    });

    testWidgets('HR finds a checked paper again on $name', (t) async {
      final m = await start(t, AppRole.hr, size, scale);
      await go(t, m, AppPage.approvals);
      await tap(t, find.text('Papers checked before'));
      expect(find.text('Nitin Verma, PAN'), findsOneWidget);
      expect(find.textContaining('Sent back'), findsOneWidget);
      await tap(t, find.text('Nitin Verma, Aadhaar'));
      expect(find.textContaining('no paper to open'), findsOneWidget);
    });

    testWidgets('a quotation starts with the GST rate of today on $name', (t) async {
      final m = await start(t, AppRole.coordinator, size, scale);
      rowsOf(await m.store.get('/sales/gst-rates')).first['ratePercent'] = 12;
      showWork(bar(t), m.workOn(AppPage.quotations).first);
      await t.pumpAndSettle();
      expect(((m.workOn(AppPage.quotations).first.job)! as dynamic).gst, 12);
      expect(find.textContaining('GST 12%'), findsWidgets);
    });

    testWidgets('customers come from all tenders at once on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, m, AppPage.customers);
      await tap(t, find.text('Add customers from tenders'));
      await tap(t, find.text('Add them'));
      expect(find.text('2 new customers added'), findsOneWidget);
    });

    testWidgets('a blank sheet is kept on the phone on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, m, AppPage.lists);
      await tap(t, find.text('Customers'));
      await tap(t, find.text('Get the blank sheet'));
      expect(find.text('Saved as customers.csv. Fill it in with Excel.'), findsOneWidget);
    });

    testWidgets('an answer can be read aloud on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, m, AppPage.assistant);
      await tap(t, find.byTooltip('Read answers aloud'));
      expect(find.byTooltip('Stop reading answers aloud'), findsOneWidget);
      await tap(t, find.text('Which tasks are late?'));
      await tap(t, find.text('Read aloud'));
      expect(find.text('Read aloud'), findsOneWidget);
      await tap(t, find.byTooltip('Start again'));
      expect(find.text('What do you want to know?'), findsOneWidget);
    });

    testWidgets('only the ticked lines of a list are saved, on $name', (t) async {
      final m = await start(t, AppRole.coordinator, size, scale);
      open(bar(t), const CheckListPage('x', customers: false));
      await t.pumpAndSettle();
      await tap(t, find.textContaining('Ready'));
      expect(find.text('Save 2 lines'), findsOneWidget);
      await tap(t, find.text('State'));
      await tap(t, find.text('Bihar'));
      expect(find.text('Dhamtari Builders'), findsNothing);
      await tap(t, find.text('Untick these 1'));
      await tap(t, find.text('Save 1 line'));
      await tap(t, find.text('Keep them for later'));
      final rows = rowsOf(await m.store.get('/sales/tender-imports/x/rows'));
      expect([for (final r in rows) r['status']], ['committed', 'valid', 'flagged']);
    });

    testWidgets('pictures, quick choices and a dealership, on $name', (t) async {
      final m = await start(t, AppRole.ceo, size, scale);
      await go(t, m, AppPage.profile);
      await tap(t, find.text('Change picture'));
      await tap(t, find.bySemanticsLabel('Picture 12'));
      expect(m.picture, 11);
      await go(t, m, AppPage.notifications);
      await tap(t, find.textContaining(RegExp('^Leave  ')));
      expect(find.text('Leave: your manager said yes'), findsOneWidget);
      expect(find.text('New task for you'), findsNothing);
      await go(t, m, AppPage.customers);
      await tap(t, find.textContaining('Repeat buyers'));
      expect(t.takeException(), isNull);
      await go(t, m, AppPage.analytics);
      await tap(t, find.text('Bilaspur'));
      expect(find.text('Only this dealership'), findsOneWidget);
      expect(find.ancestor(of: find.text('Only this dealership'), matching: find.byType(Scaffold)),
          findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Finance').last);
      expect(find.text('Who works here'), findsOneWidget);
      expect(find.text('Vikram Jain'), findsOneWidget);
    });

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
