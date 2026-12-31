// The live pages against a small stand-in for the server.
import 'dart:convert';

import 'package:apeps/mobile/accounts.dart';
import 'package:apeps/mobile/app.dart';
import 'package:apeps/mobile/jobs.dart';
import 'package:apeps/mobile/live/api.dart';
import 'package:apeps/mobile/live/live_model.dart';
import 'package:apeps/mobile/live/push.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phone extends PhoneMessages {
  late ValueChanged<String> address;
  int starts = 0;
  @override
  Future<void> start(
      {required ValueChanged<String> onAddress,
      required ValueChanged<Map<String, dynamic>> onTap,
      required VoidCallback onArrived}) async {
    starts++;
    (address = onAddress)('phone-1');
  }
}

class _Server {
  bool online = true;
  final sent = <(String, Map<String, dynamic>)>[];
  final did = <String>[];
  final refuse = <String, String>{};
  final answers = <String, Object>{
    '/auth/me': {
      'userId': 'me', 'name': 'Test Person',
      'memberships': [{'unitName': 'North'}],
    },
    '/auth/onboarding': {
      'termsVersion': '1', 'termsAccepted': true, 'identityConfirmed': true,
      'passwordPending': false, 'passwordOverdue': false,
    },
    '/tasks': {'rows': <Object>[]},
    '/hr/admin/employees': [
      {'id': 'me', 'name': 'Test Person', 'role_code': 'hr_manager', 'unit_name': null},
      {'id': 'a', 'name': 'Same Name', 'role_code': 'staff', 'unit_name': 'North'},
      {'id': 'b', 'name': 'Same Name', 'role_code': 'staff', 'unit_name': 'North'},
    ],
  };

  Future<http.Response> call(http.Request r) async {
    if (!online) throw http.ClientException('off');
    final path = r.url.path;
    if (refuse[path] case final why?) {
      return http.Response(jsonEncode({'detail': why}), 403);
    }
    if (r.method != 'GET') {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      if (path == '/notifications/devices') did.add('${r.method} ${body['token']}');
      sent.add((path, body));
      return http.Response('{}', 200);
    }
    return http.Response(jsonEncode(answers[path] ?? []), 200);
  }

  LiveModel model() =>
      LiveModel(Api('http://test', client: MockClient(call)), const {});
}

Future<void> _open(WidgetTester tester, LiveModel model, AppRole role) async {
  tester.view.physicalSize = const Size(412, 892);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  model.viewAs(role);
  await tester.pumpWidget(MobileSampleApp(skipIntro: true, model: model));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no server shows why, and tries again', (tester) async {
    final server = _Server()..online = false;
    await _open(tester, server.model(), AppRole.finance);
    expect(find.text(Api.noConnection), findsOneWidget);
    server.online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test'), findsWidgets);
    expect(find.text('Nothing planned today'), findsOneWidget);
    // Going offline later keeps the page and says so.
    server.online = false;
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();
    expect(find.text(Api.noConnection), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('HR marks people by id and never themselves', (tester) async {
    final server = _Server(), model = server.model();
    await _open(tester, model, AppRole.hr);
    expect([for (final s in model.team) s.key], ['a', 'b']);
    expect(await tester.runAsync(() => model.saveMarks(0, {'b': DayMark.sick})), isNull);
    expect(server.sent.single.$1, '/hr/attendance/mark-bulk');
    expect(server.sent.single.$2['marks'],
        [{'employeeId': 'b', 'absenceCode': 'SL'}]);
  });

  testWidgets('what the server refuses is not shown as done', (tester) async {
    final server = _Server(), model = server.model();
    server.answers['/hr/leave-requests'] = [
      {
        'id': 'l1', 'employeeName': 'Asha Rao', 'role': 'staff', 'leaveType': 'cl',
        'startDate': '2027-01-04', 'endDate': '2027-01-05', 'reason': 'Family',
      },
    ];
    server.refuse['/hr/leave-requests/l1/hr-approval'] = 'already decided';
    await _open(tester, model, AppRole.hr);
    final item = model.workOn(AppPage.approvals).single;
    expect(await tester.runAsync(() => model.decide(item, true, 'Approved')), 'Already decided');
    expect(item.result, isNull);
    server.refuse.clear();
    expect(await tester.runAsync(() => model.decide(item, true, 'Approved')), isNull);
    expect(server.sent.single.$2, {'approve': true});
  });

  testWidgets('messages come to this phone until the person signs out', (tester) async {
    SharedPreferences.setMockInitialValues({'apeps.welcomed.me': true});
    final server = _Server(), phone = _Phone();
    (server.answers['/auth/me']! as Map)['role'] = 'finance_manager';
    final model = LiveModel(Api('http://test', client: MockClient(server.call)), const {},
        accounts: SampleAccounts(), messages: phone,
        memory: await SharedPreferences.getInstance());
    await _open(tester, model, AppRole.finance);
    expect(server.did, ['POST phone-1']);
    model.refresh();
    await tester.pumpAndSettle();
    expect(phone.starts, 1);
    phone.address('phone-2');
    await tester.pumpAndSettle();
    model.signOut();
    await tester.pumpAndSettle();
    expect(server.did, ['POST phone-1', 'POST phone-2', 'DELETE phone-2']);
    expect(find.text('Sign in'), findsWidgets);
  });
}
