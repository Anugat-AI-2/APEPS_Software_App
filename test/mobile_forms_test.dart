// The fuller sales forms and the filters above the lists.
import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/kit.dart' show blankSheet, open;
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/live/device.dart' show PhoneVoice;
import 'package:apeps/mobile/live/places.dart';
import 'package:apeps/mobile/place_field.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/sample_store.dart';
import 'package:apeps/mobile/screens/leave_pages.dart';
import 'package:apeps/mobile/screens/list_pages.dart';
import 'package:apeps/mobile/store.dart';
import 'package:apeps/mobile/work.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

    testWidgets('a deal gets its papers, the advance and the payment on $name', (t) async {
      final m = await start(t, AppRole.finance, size, scale);
      await go(t, m, AppPage.paperwork);
      Future<Json> first(String payment) async => rowsOf(await m.store.get('/sales/finance/tickets'))
          .firstWhere((t) => t['payment_status'] == payment);
      final who = '${(await first('pending'))['customer_name']}';
      await tap(t, find.text(who));
      await tap(t, find.text('Purchase order and advance are here').hitTestable());
      await tap(t, find.text('Yes, all here'));
      expect(find.text('Purchase order and advance are here'), findsNothing);
      await write(t, 'Registration number', 'JH01AB1234');
      await tap(t, find.text('Save the registration').hitTestable());
      await tap(t, find.text(who));
      await write(t, 'Invoice number', 'INV-7');
      await tap(t, find.text('Save the invoice').hitTestable());
      await tap(t, find.text(who));
      await tap(t, find.text('Everything is done').hitTestable());
      expect(find.textContaining('Waiting for the payment'), findsOneWidget);
      await tap(t, find.text(who));
      await write(t, 'Bank reference number', 'UTR-9');
      await tap(t, find.text('Save the payment').hitTestable());
      expect(find.text('$who: paid and matched'), findsOneWidget);
      final now = await first('reconciled');
      expect(now['customer_name'], who);
      expect(now['bank_reference_number'], 'UTR-9');
    });

    testWidgets('a place from GPS numbers on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      await t.pumpAndSettle();
      SitePlace? got;
      final at = t.element(find.byType(Scaffold).first);
      pickPlace(at).then((p) => got = p);
      await t.pumpAndSettle();
      await write(t, 'Or write the GPS numbers', 'Ranchi');
      await tap(t, find.text('Use these numbers'));
      expect(find.textContaining('Write two numbers with a comma'), findsOneWidget);
      await write(t, 'Or write the GPS numbers', '23.3441, 85.3096');
      await tap(t, find.text('Use these numbers'));
      expect((got?.latitude, got?.longitude, got?.pin), (23.3441, 85.3096, '834008'));
      expect(m.toString(), isNotEmpty);
    });

    testWidgets('a paper HR has not checked can be taken back on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      await m.store.post('/hr/onboarding/documents',
          {'docType': 'pan', 'objectKey': 'k', 'fileName': 'pan.jpg'});
      open(t.element(find.byType(Scaffold).first), MyPapersPage(onHelp: () {}));
      await t.pumpAndSettle();
      await tap(t, find.text('HR is checking it. Tap to take it back'));
      await tap(t, find.text('Take it back'));
      expect(rowsOf(await m.store.get('/hr/onboarding/documents')), isEmpty);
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

  test('people and incentive steps from a file are checked before they are sent', () {
    final people = [
      for (final r in const [
        {'name': 'Asha', 'email': 'a@test.in', 'role': 'Sales Manager', 'managername': 'boss one'},
        {'name': '', 'email': 'a@test.in', 'managername': 'Nobody'},
      ]) RowKind.team.send(r),
    ];
    final wrong = RowKind.team.problems(people, [{'id': 'b1', 'name': 'Boss One', 'email': 'b@test.in'}]);
    expect(people.first, containsPair('role', 'sales_manager'));
    expect(people.first, containsPair('managerId', 'b1'));
    expect(people.first['employeeId'], isNot(people.last['employeeId']));
    expect(wrong.map((w) => w['message']),
        ['no name', 'a@test.in is in the file twice', 'nobody on the team is called Nobody']);

    List<Json> steps(List<(String, String)> of) => [
          for (final (from, to) in of)
            RowKind.steps.send({'label': 'x', 'min units': from, 'max units': to,
              'incentive per unit (inr)': '5,000'}),
        ];
    final good = steps([('1', '2'), ('3', '')]);
    expect(RowKind.steps.problems(good, const []), isEmpty);
    expect(good.first['incentivePerUnit'], 5000);
    expect(RowKind.steps.problems(steps([('1', '3'), ('3', '')]), const []), hasLength(1));
    expect(RowKind.steps.problems(steps([('1', ''), ('3', '')]), const []), hasLength(1));
  });

  test('GPS numbers and the address of a point', () async {
    expect(pointIn('23.3441, 85.3096'), (23.3441, 85.3096));
    expect(pointIn('85.3, 23.3'), isNull);
    expect(pointIn('Ranchi'), isNull);
    MockClient says(String state) => MockClient((_) async => http.Response(
        '{"display_name": "Kanke Road, Ranchi, $state, India", "address": {"road": "Kanke Road", '
        '"city": "Ranchi", "state_district": "Ranchi District", "state": "$state", "postcode": "834 008"}}', 200));
    final p = await addressAt(23.3, 85.3, web: says('Jharkhand'));
    expect((p?.street, p?.town, p?.district, p?.pin), ('Kanke Road', 'Ranchi', 'Ranchi', '834008'));
    expect(addressAt(22.5, 88.3, web: says('West Bengal')), throwsA(isA<ApiProblem>()));
    expect(await addressAt(23.3, 85.3, web: MockClient((_) async => http.Response('no', 500))), isNull);
  });
}
