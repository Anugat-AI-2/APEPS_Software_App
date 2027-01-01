import 'dart:convert';
import 'dart:typed_data';

import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/lead_widgets.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:apeps/mobile/sample_data.dart';
import 'package:apeps/mobile/sheet.dart';
import 'package:apeps/mobile/store.dart';
import 'package:archive/archive.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mobile_samples_helpers.dart';

/// Running the app: people, places, roles, lists, releases.
void main() {
  setUpAll(loadFont);

  BuildContext bar(WidgetTester t) => t.element(find.byType(FloatingBar, skipOffstage: false));
  Future<Store> start(WidgetTester t, AppRole role, AppPage page, Size size, double scale) async {
    phone(t, size, scale);
    await t.pumpWidget(const MobileSampleApp(skipIntro: true));
    final m = SampleScope.of(bar(t))..viewAs(role);
    await t.pumpAndSettle();
    openPage(bar(t), page);
    await t.pumpAndSettle();
    return m.store;
  }

  Future<void> write(WidgetTester t, String label, String text) async {
    final box = find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
        matching: find.byType(EditableText));
    await t.ensureVisible(box.first);
    await t.enterText(box.first, text);
    await t.pumpAndSettle();
  }

  Future<Json> person(Store s, String name) async =>
      rowsOf(await s.get('/admin/users?includeInactive=true')).firstWhere((p) => p['name'] == name);

  for (final (name, size, scale) in phones) {
    testWidgets('a person is added, moved, stopped and started on $name', (t) async {
      final s = await start(t, AppRole.admin, AppPage.logins, size, scale);
      await tap(t, find.text('Add a person'));
      await tap(t, find.text('Add and send the invite'));
      expect(find.text('Choose a place.'), findsOneWidget);
      await write(t, 'Full name', 'Lalita Horo');
      await write(t, 'Employee ID', 'HG-0200');
      await write(t, 'Work email', 'lalita@example.com');
      await write(t, 'Mobile number', '9400000099');
      await tap(t, find.text('Job role'));
      await tap(t, find.text('Sales Manager').last);
      await tap(t, find.text('Where they work'));
      await tap(t, find.text('Bilaspur').last);
      await tap(t, find.text('Manager'));
      await t.scrollUntilVisible(find.text('Meera Iyer'), 120,
          scrollable: find.byType(Scrollable).last);
      await tap(t, find.text('Meera Iyer').last);
      await tap(t, find.text('Add and send the invite'));
      var p = await person(s, 'Lalita Horo');
      expect((p['role'], p['unitName'], p['managerId']), ('sales_manager', 'Bilaspur', 'Meera Iyer'));

      await t.enterText(find.byType(EditableText).first, 'lalita');
      await t.pumpAndSettle();
      await tap(t, find.text('Lalita Horo'));
      await tap(t, find.text('Change the details'));
      await tap(t, find.text('Manager'));
      await tap(t, find.text('Nobody').last);
      await tap(t, find.text('Save changes'));
      expect((await person(s, 'Lalita Horo'))['managerId'], isNull);

      // Only the CEO changes a job somebody has.
      await tap(t, find.text('Change the job role'));
      await tap(t, find.text('Finance Executive').last);
      expect((await person(s, 'Lalita Horo'))['role'], 'sales_manager');
      expect(find.textContaining('waits for the CEO'), findsOneWidget);

      // The message at the bottom goes away first.
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      await tap(t, find.text('Stop this login'));
      await tap(t, find.text('Stop the login'));
      p = await person(s, 'Lalita Horo');
      expect(p['isActive'], false);
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      await tap(t, find.text('Start this login again'));
      expect((await person(s, 'Lalita Horo'))['isActive'], true);
    });

    testWidgets('a role, a dealership and a release are made on $name', (t) async {
      final s = await start(t, AppRole.admin, AppPage.places, size, scale);
      await tap(t, find.text('Add a dealership'));
      await write(t, 'Name', 'Korba');
      await tap(t, find.text('Create Korba'));
      expect(rowsOf((await s.get('/org') as Json)['units']).last['name'], 'Korba');

      openPage(bar(t), AppPage.releases);
      await t.pumpAndSettle();
      await tap(t, find.text('Give to all'));
      await tap(t, find.text('Give it to everyone'));
      expect((await s.get('/releases') as Json)['live']['version'], 'V1.002');
      await tap(t, find.text('Go back to V1.001'));
      await tap(t, find.text('Go back'));
      expect((await s.get('/releases') as Json)['live']['version'], 'V1.001');
    });

    testWidgets('a tender list is corrected and saved on $name', (t) async {
      final s = await start(t, AppRole.gmSales, AppPage.lists, size, scale);
      await tap(t, find.text('Tenders December.xlsx'));
      await tap(t, find.textContaining('no name'));
      await write(t, 'Name of the company', 'Kanker Infra');
      await tap(t, find.text('Save this line'));
      await tap(t, find.text('Save 3 lines'));
      expect(find.text('1 outside Jharkhand'), findsOneWidget);
      await tap(t, find.text('Save them anyway'));
      expect(rowsOf(await s.get('/sales/tender-imports/l1/rows')).every((l) => l['status'] == 'committed'),
          isTrue);
      await tap(t, find.byTooltip('Back'));

      // This one is read on the phone.
      await tap(t, find.text('Machines you sell'));
      await tap(t, find.text('Choose the file'));
      expect(find.text('Haul Truck 60'), findsOneWidget);
      await tap(t, find.text('Save all 1'));
      expect(rowsOf(await s.get('/sales/products')).any((p) => p['name'] == 'Haul Truck 60'), isTrue);
    });

    testWidgets('the steps of selling must add up to 100 on $name', (t) async {
      final s = await start(t, AppRole.gmSales, AppPage.salesSteps, size, scale);
      await tap(t, find.text('Change names or percent'));
      await write(t, 'Percent', '30');
      expect(find.text('It adds up to 110, not 100'), findsOneWidget);
      await write(t, 'Percent', '20');
      await write(t, 'Name', 'Show the machine');
      await tap(t, find.text('Save the steps'));
      expect(rowsOf(await s.get('/sales/visit-stages')).first['label'], 'Show the machine');
    });
  }

  testWidgets('More leaves out what somebody may not do', (t) async {
    await start(t, AppRole.staff, AppPage.more, const Size(412, 892), 1);
    expect(find.text('Staff and logins'), findsNothing);
    SampleScope.of(bar(t)).viewAs(AppRole.ceo);
    await t.pumpAndSettle();
    openPage(bar(t), AppPage.more);
    await t.pumpAndSettle();
    expect(find.text('Staff and logins', skipOffstage: false), findsOneWidget);
    expect(find.text('Test room', skipOffstage: false), findsNothing);
  });

  test('reads CSV and Excel lists', () {
    final csv = readList('a.csv', Uint8List.fromList(utf8.encode(
        '\uFEFFModel, Category\r\n"Mixer, 2.5","Say ""hi"""\r\n\r\nLoader,\r\n')));
    expect(csv, [
      {'model': 'Mixer, 2.5', 'category': 'Say "hi"'},
      {'model': 'Loader', 'category': ''},
    ]);

    List<int> x(String s) => utf8.encode(s);
    final zip = Archive()
      ..addFile(ArchiveFile.bytes('xl/sharedStrings.xml',
          x('<sst><si><t>Name</t></si><si><r><t>Ab</t></r><r><t>c</t></r></si></sst>')))
      ..addFile(ArchiveFile.bytes('xl/worksheets/sheet1.xml', x('<worksheet><sheetData>'
          '<row><c r="A1" t="s"><v>0</v></c><c r="C1" t="inlineStr"><is><t>Date</t></is></c></row>'
          '<row><c r="A2" t="s"><v>1</v></c><c r="C2"><v>46022</v></c></row>'
          '</sheetData></worksheet>')));
    final rows = readList('a.xlsx', Uint8List.fromList(ZipEncoder().encode(zip)));
    expect(rows.single, {'name': 'Abc', 'date': '46022'});

    expect(dayInCell('46022'), '2025-12-31');
    expect(dayInCell('5/11/26'), '2026-11-05');
    expect(dayInCell('2026-11-05T00:00'), '2026-11-05');
    expect(dayInCell('soon'), isNull);
    expect(() => readList('a.xlsx', Uint8List(3)), throwsA(isA<ApiProblem>()));
    expect(() => readList('a.csv', Uint8List.fromList(x('Name'))), throwsA(isA<ApiProblem>()));
  });
}
