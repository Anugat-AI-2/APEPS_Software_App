import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/compact.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/guides.dart';
import 'package:apeps/mobile/kit.dart';
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/screens/customer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mobile_samples_helpers.dart';

/// The pages under More, and what can be done on them.
void main() {
  setUpAll(loadFont);

  BuildContext bar(WidgetTester t) => t.element(find.byType(FloatingBar, skipOffstage: false));
  SampleModel model(WidgetTester t) => SampleScope.of(bar(t));

  Future<SampleModel> start(WidgetTester t, AppRole role,
      [Size size = const Size(412, 892), double scale = 1]) async {
    phone(t, size, scale);
    await t.pumpWidget(const MobileSampleApp(skipIntro: true));
    model(t).viewAs(role);
    await t.pumpAndSettle();
    return model(t);
  }

  Future<void> go(WidgetTester t, AppPage page) async {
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

  /// Long lists only build what is near the screen.
  Future<void> down(WidgetTester t, Finder what) async {
    await t.scrollUntilVisible(what, 200,
        scrollable: find.byType(Scrollable).hitTestable().first, maxScrolls: 40);
    await tap(t, what);
  }

  for (final (name, size, scale) in phones) {
    for (final role in AppRole.values) {
      testWidgets('${role.label} opens every page on $name', (t) async {
        await start(t, role, size, scale);
        for (final page in {...role.bar.skip(1), ...role.moreOwn, ...AppRole.moreEveryone}) {
          await go(t, page);
          expect(find.textContaining('comes in'), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          // The page behind the first row of each kind.
          final rows = find.byType(LinkRow).evaluate().length;
          if (page == AppPage.more || page == AppPage.profile) continue;
          for (var i = 0; i < rows && i < 3; i++) {
            final row = find.byType(LinkRow).at(i);
            if ((t.widget(row) as LinkRow).onTap == null) continue;
            await tap(t, row);
            expect(find.byType(CircularProgressIndicator), findsNothing);
            Navigator.of(bar(t)).popUntil((r) => r.isFirst);
            await t.pumpAndSettle();
            await go(t, page);
          }
          Navigator.of(bar(t)).popUntil((r) => r.isFirst);
          await t.pumpAndSettle();
        }
        // Each guide ends on a page this role has.
        final has = {...role.bar, ...role.moreOwn, ...AppRole.moreEveryone};
        for (final g in guidesFor(role)) {
          expect(has, contains(g.place), reason: '${g.id} for ${role.label}');
        }
      });
    }

    testWidgets('a lead from start to Finance on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      await go(t, AppPage.sales);
      await tap(t, find.text('Add a lead').hitTestable());
      await tap(t, find.text('Save lead'));
      expect(find.text('Write the company name.'), findsOneWidget);
      await write(t, 'Company name', 'Test Roads');
      await write(t, 'Who do you speak to?', 'A Person');
      await write(t, 'Phone number', '9876543210');
      await write(t, 'GST number', '20abcde1234f1z5');
      await tap(t, find.text('Place on the map'));
      await write(t, 'Or look for it', 'Bundu');
      await tap(t, find.text('Search the map'));
      await tap(t, find.text('Bundu').last);
      // The town, district and PIN code are filled in from it.
      expect(find.text('835204'), findsOneWidget);
      await tap(t, find.text('District').last);
      await tap(t, find.text('Bokaro').last);
      await tap(t, find.byIcon(Icons.add_circle_rounded));
      await tap(t, find.text('Save lead'));
      final lead = m.leads.last;
      expect(lead.customer, 'Test Roads');
      expect(find.text('Test Roads is added'), findsOneWidget);

      // The rest of the deal, from a lead whose quotation was shared.
      final deal = m.leads.firstWhere((l) => m.quoteOf(l) != null && l.need == LeadNeed.shareQuotation);
      await m.quotationShared(deal);
      await t.pumpAndSettle();
      openCustomer(bar(t), deal);
      await t.pumpAndSettle();
      await tap(t, find.text('Agree final price').hitTestable());
      await tap(t, find.text('Yes, this is the final price'));
      await tap(t, find.text('Hand to Finance').hitTestable());
      await tap(t, find.text('A bank pays for it'));
      await tap(t, find.widgetWithText(PrimaryButton, 'Hand to Finance'));
      await tap(t, find.textContaining("Add bank's order").hitTestable());
      await tap(t, find.text('Add the PDF'));
      await tap(t, find.text('Send to my GM'));
      expect(deal.step, LeadStep.finance);
      expect(deal.need, LeadNeed.nothing);
    });

    testWidgets('losing a lead asks why on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      final lead = m.leads.first, before = m.leads.length;
      openCustomer(bar(t), lead);
      await t.pumpAndSettle();
      await down(t, find.text('We lost this one'));
      await tap(t, find.text('Price was too high'));
      await tap(t, find.text('Mark as lost'));
      expect(m.leads.length, before - 1);
    });

    testWidgets('sign out, wrong email, code and back in on $name', (t) async {
      await start(t, AppRole.finance, size, scale);
      await go(t, AppPage.profile);
      await down(t, find.text('Change password'));
      await write(t, 'Password you use now', 'old');
      await write(t, 'New password', 'Better1234');
      await tap(t, find.text('Save new password'));
      expect(find.text('Your password is changed'), findsOneWidget);
      // The note at the bottom goes away by itself.
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      await down(t, find.widgetWithText(CompactRow, 'Sign out'));
      await tap(t, find.widgetWithText(PrimaryButton, 'Sign out'));
      await tap(t, find.text('Forgot password'));
      await write(t, 'Work email', 'nobody');
      await tap(t, find.text('Send the code'));
      expect(find.text('Write your work email.'), findsOneWidget);
      await write(t, 'Work email', 'me@example.com');
      await tap(t, find.text('Send the code'));
      await write(t, 'Code from the email', '123456');
      await write(t, 'New password', 'short');
      await tap(t, find.text('Save new password'));
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      await write(t, 'New password', 'Longer1234');
      await tap(t, find.text('Save new password'));
      expect(find.textContaining('Sign in with the new one'), findsOneWidget);
      await write(t, 'Password', 'Longer1234');
      await tap(t, find.widgetWithText(PrimaryButton, 'Sign in'));
      expect(find.byType(FloatingBar), findsOneWidget);
    });

    testWidgets('tasks, meetings and questions on $name', (t) async {
      final m = await start(t, AppRole.gmSales, size, scale);
      await go(t, AppPage.tasks);
      final before = m.tasks.length;
      await tap(t, find.text('New task').hitTestable());
      await write(t, 'What needs doing?', 'Call the bank');
      await tap(t, find.text('Save task'));
      expect(m.tasks.length, before + 1);
      await tap(t, find.text('Call the bank'));
      await tap(t, find.text('Say how far you are'));
      await t.drag(find.byType(Slider), const Offset(60, 0));
      await t.pumpAndSettle();
      await tap(t, find.text('Save'));
      expect(find.textContaining('% done'), findsWidgets);
      await tap(t, find.text('Mark as finished'));
      expect(m.tasks.last.done, isTrue);
      await tap(t, find.byTooltip('Back'));

      await go(t, AppPage.calendar);
      await tap(t, find.text('New meeting').hitTestable());
      await write(t, 'What is it about?', 'Plan the week');
      await tap(t, find.text('Time').last);
      await tap(t, find.text('OK'));
      await write(t, 'Where?', 'Office');
      await tap(t, find.text('Save meeting'));
      await tap(t, find.text('Plan the week'));
      await tap(t, find.text('Call off this meeting'));
      expect(find.text('Plan the week'), findsNothing);
      await tap(t, find.byTooltip('Back'));

      await go(t, AppPage.assistant);
      await tap(t, find.byTooltip('Speak'));
      await tap(t, find.byTooltip('Send'));
      expect(find.text('What is planned for today?'), findsWidgets);
      await tap(t, find.text('Ask a person'));
      await write(t, 'What is the problem?', 'I cannot see a customer');
      await tap(t, find.text('Send'));
      expect(find.text('I cannot see a customer'), findsOneWidget);
    });
  }

  testWidgets('targets, prices and paperwork are saved', (t) async {
    await start(t, AppRole.gmSales);
    await go(t, AppPage.team);
    await tap(t, find.text('Rajat Sharma'));
    await write(t, 'Machines to sell', '9');
    await tap(t, find.text('Save target'));
    expect(find.textContaining('of 9 machines'), findsOneWidget);
    await tap(t, find.byTooltip('Back'));

    await go(t, AppPage.prices);
    await tap(t, find.textContaining('before tax'));
    await tap(t, find.text('Change the price'));
    await write(t, 'Price before tax', '100');
    expect(find.text('The lowest price is above the price.'), findsOneWidget);
    await write(t, 'Lowest price', '90');
    await tap(t, find.text('Save new price'));
    expect(find.text('₹100'), findsWidgets);
    await tap(t, find.byTooltip('Back'));
    await tap(t, find.byTooltip('Back'));

    model(t).viewAs(AppRole.financeStaff);
    await t.pumpAndSettle();
    await go(t, AppPage.paperwork);
    await tap(t, find.textContaining('Nothing done yet'));
    await write(t, 'Registration number', 'jh01ab1234');
    await tap(t, find.text('Save the registration'));
    expect(find.textContaining('Registered'), findsWidgets);
  });

  testWidgets('a notification is read once opened, and leads on', (t) async {
    final m = await start(t, AppRole.salesManager);
    final before = m.unread;
    expect(before, greaterThan(0));
    await tap(t, find.byTooltip('Notifications, $before new'));
    await tap(t, find.text('Your visit counts now'));
    expect(m.unread, before - 1);
    expect(find.text('Notifications'), findsNothing);
    await go(t, AppPage.notifications);
    await tap(t, find.text('Mark all as read'));
    expect(m.unread, 0);
  });

  for (final (name, size, scale) in phones) {
    testWidgets('a lead is corrected and its visit cancelled on $name', (t) async {
      final m = await start(t, AppRole.salesManager, size, scale);
      final lead = m.events.firstWhere((e) => e.lead != null && !e.done).lead!;
      Navigator.of(bar(t)).push(MaterialPageRoute(builder: (_) => CustomerPage(lead: lead)));
      await t.pumpAndSettle();
      await down(t, find.widgetWithText(TextButton, 'Change'));
      await tap(t, find.text('Cancel this visit'));
      await tap(t, find.text('Customer is away'));
      await tap(t, find.text('Cancel this visit'));
      expect(m.events.where((e) => e.lead == lead && !e.done), isEmpty);

      await down(t, find.text('Change the details'));
      await write(t, 'Company name', 'New Name Works');
      await write(t, 'PIN code', '12');
      await tap(t, find.text('Save changes'));
      expect(find.text('A PIN code has 6 digits.', skipOffstage: false), findsOneWidget);
      await write(t, 'PIN code', '834001');
      await tap(t, find.text('Save changes'));
      expect(find.text('New Name Works', skipOffstage: false), findsWidgets);
      expect(m.leads.map((l) => l.customer), contains('New Name Works'));
    });

    testWidgets('extra leave, a customer and a machine are changed on $name', (t) async {
      final m = await start(t, AppRole.hr, size, scale);
      await go(t, AppPage.directory);
      await down(t, find.text('Rajat Sharma'));
      await tap(t, find.text('Give extra leave'));
      await tap(t, find.text('Casual leave').last);
      await tap(t, find.text('2').last);
      await write(t, 'What is it for?', 'Worked on Sunday');
      await tap(t, find.text('Give the days'));
      await t.scrollUntilVisible(find.text('7 left'), 200,
          scrollable: find.byType(Scrollable).hitTestable().first);
      await tap(t, find.byTooltip('Back'));

      m.viewAs(AppRole.gmSales);
      await t.pumpAndSettle();
      await go(t, AppPage.customers);
      await down(t, find.text('Tandula Mines'));
      await tap(t, find.text('Change the details'));
      await write(t, 'Who to speak to', 'Leela Sahu');
      await tap(t, find.text('Save customer'));
      expect(find.text('Leela Sahu'), findsOneWidget);
      await tap(t, find.byTooltip('Back'));

      await go(t, AppPage.prices);
      await tap(t, find.textContaining('before tax'));
      await tap(t, find.text('Stop selling it'));
      expect(find.text('Sell it again'), findsOneWidget);
      await tap(t, find.byTooltip('Back'));
      expect(find.textContaining('Not sold now'), findsOneWidget);
    });
  }

  testWidgets('a tapped phone message opens its page', (t) async {
    final m = await start(t, AppRole.salesManager);
    m.openFromMessage({'eventType': 'visit.hr_approved', 'subjectKind': 'visit', 'subjectId': '1'});
    await t.pumpAndSettle();
    expect(m.role.bar[m.tab], AppPage.sales);
    expect(m.fromMessage, isNull);
  });
}
