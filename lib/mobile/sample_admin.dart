import 'kit.dart' show roleName;
import 'sample_data.dart';
import 'store.dart';

/// The Administrator's part of the samples: people, places, roles, the plan,
/// the test room, releases and lists.
class SampleAdmin {
  SampleAdmin(this.model, List<Json> everyone) {
    for (final (i, p) in everyone.indexed) {
      final unit = _units.where((u) => u['name'] == p['location']).firstOrNull;
      people.add({
        ...p, 'employeeId': 'HG-01${10 + i}', 'phone': i == 9 ? null : '94000000${10 + i}',
        'email': '${'${p['name']}'.toLowerCase().replaceAll(' ', '.')}@example.com',
        'unitId': unit?['id'], 'unitName': unit?['name'], 'departmentId': null,
        'managerId': p['managerId'] == '' || i == 11 ? null : p['managerId'],
        'lastSeenAt': i == 6 ? null : _ago(i % 4 == 3 ? 12 : i % 3),
      });
    }
    people.add({
      'id': 'Suraj Tigga', 'name': 'Suraj Tigga', 'employeeId': 'HG-0140', 'role': 'pending',
      'email': 'suraj.tigga@example.com', 'phone': '9400000040', 'designation': 'Sales officer',
      'unitId': 'u3', 'unitName': 'Bhilai', 'managerId': 'Meera Iyer', 'managerName': 'Meera Iyer',
      'isActive': true, 'lastSeenAt': null,
    });
  }
  final SampleModel model;
  final people = <Json>[];
  int _made = 0;
  String get _newId => 'made-${++_made}';
  static String _ago(int days) =>
      SampleModel.inDays(-days).add(const Duration(hours: 9)).toIso8601String();
  static String _day(int days) => isoDay(SampleModel.inDays(days));
  static const ApiProblem _gone = ApiProblem('This is not here any more.');
  static Json _by(List<Json> all, String id) =>
      all.firstWhere((x) => x['id'] == id, orElse: () => throw _gone);

  final _units = <Json>[
    for (final (i, n) in const ['Raipur', 'Bilaspur', 'Bhilai'].indexed)
      {'id': 'u${i + 1}', 'name': n, 'businessLine': 'dealership'},
  ];
  late final _departments = <Json>[
    {'id': 'd1', 'name': 'Sales', 'unitId': 'u1'},
    {'id': 'd2', 'name': 'Service', 'unitId': 'u1'},
    {'id': 'd3', 'name': 'Finance', 'unitId': null},
  ];
  late final _asked = <Json>[
    {'id': 'r1', 'targetUserId': 'Rohit Verma', 'targetUserName': 'Rohit Verma',
      'currentRole': 'finance_executive', 'requestedRole': 'finance_manager',
      'requestedByName': 'Kavya Nair', 'status': 'pending', 'createdAt': _ago(1)},
  ];
  late final _did = <Json>[
    {'action': 'user.created', 'actorName': 'Kavya Nair', 'targetName': 'Suraj Tigga', 'at': _ago(1)},
    {'action': 'department.created', 'actorName': 'Kavya Nair', 'targetName': 'Service', 'at': _ago(4)},
  ];
  void _log(String action, String who) => _did.insert(0,
      {'action': action, 'actorName': model.role.person, 'targetName': who, 'at': _ago(0)});
  final _jobs = <String, List<Json>>{};
  Json? _import;

  static const _rights = [
    ('sales.create_lead', 'sales', 'Create leads', 'Add a new customer to sell to.'),
    ('sales.approve_lead', 'sales', 'Approve new leads', 'Decide leads that others added.'),
    ('sales.manage_prices', 'sales', 'Change prices', 'Add machines and set their price.'),
    ('sales.set_targets', 'sales', 'Set targets', 'Machines and visits for each person.'),
    ('finance.verify_payment', 'finance', 'Check payments', 'Confirm money that arrived.'),
    ('leave.approve_hr', 'hr', 'Approve leave', 'The last yes on a leave request.'),
    ('attendance.mark_others', 'hr', 'Mark attendance', 'For other people.'),
    ('tasks.assign', 'tasks', 'Give tasks', 'To other people.'),
    ('users.manage', 'platform', 'Manage logins', 'Add people and stop logins.'),
  ];
  late final _roles = <Json>[
    for (final (code, label, rights) in const [
      ('ceo', 'Managing Director / CEO', [0, 1, 2, 3, 5, 6, 7, 8]),
      ('gm_sales', 'GM - Sales', [0, 1, 2, 3, 7]),
      ('sales_manager', 'Sales Manager', [0]),
      ('sales_executive', 'Sales Coordinator', [0]),
      ('finance_manager', 'Finance Manager', [2, 4, 7]),
      ('finance_executive', 'Finance Executive', [4]),
      ('hr_manager', 'HR & Admin Manager', [5, 6, 7]),
      ('pending', 'Awaiting role', <int>[]),
    ])
      {'code': code, 'label': label, 'description': '', 'isSystem': true, 'isActive': true,
        'permissions': [for (final i in rights) _rights[i].$1]},
    {'code': 'service_head', 'label': 'Service Head', 'description': 'Looks after the workshop',
      'isSystem': false, 'isActive': true, 'permissions': ['tasks.assign']},
  ];

  int _plan = 30;
  static Json _planOf(int n) =>
      {'people': n, 'monthlyFixed': const {30: 49300, 60: 73950, 90: 103530, 120: 129412.5}[n]};

  late final _tickets = <Json>[
    {'id': 't1', 'raisedBy': 'Farah Ali', 'roleCode': 'sales_manager', 'status': 'open',
      'message': 'I cannot see the price of the new crusher plant.', 'adminNote': null,
      'createdAt': _ago(0)},
    {'id': 't2', 'raisedBy': 'Kiran Yadav', 'roleCode': 'store_keeper', 'status': 'resolved',
      'message': 'How do I change my phone number?', 'adminNote': 'HR changed it for you.',
      'createdAt': _ago(6)},
  ];
  late final _testers = <Json>[
    {'id': 'p1', 'name': 'Ravi Kujur', 'email': 'ravi@example.com', 'roleLabel': 'Sales Manager',
      'unitName': 'TEST Raipur', 'kind': 'normal', 'active': true, 'standIn': false},
  ];
  final _testUnits = <Json>[
    {'id': 'tu1', 'name': 'TEST Raipur', 'people': 1, 'machines': 8},
  ];
  bool _filled = false;
  late final _releases = <String, dynamic>{
    'live': {'version': 'V1.001', 'title': 'First version', 'rolledOutAt': _ago(20),
      'switches': <Json>[]},
    'testing': <Json>[
      {'version': 'V1.002', 'title': 'Better quotations', 'switches': <Json>[
        {'key': 'photo_quote', 'label': 'Photos in the quotation', 'onForEveryone': false},
      ]},
    ],
    'earlier': <Json>[],
  };

  final _steps = <Json>[
    for (final (i, (label, part)) in const [
      ('Show the machine and give a quotation', 20), ('Agree the final price', 30),
      ('Order, advance and bank papers', 40), ('Order won', 10),
    ].indexed)
      {'stageKey': 'stage_${i + 1}', 'label': label, 'weightPct': part, 'sortOrder': i + 1},
  ];
  bool _auto = false;
  String _rule = 'block';
  late final _lists = <Json>[
    {'id': 'l1', 'original_filename': 'Tenders December.xlsx', 'status': 'review',
      'target': 'tender', 'remaining_rows': 3, 'created_at': _ago(1)},
  ];
  final _lines = <Json>[
    for (final (i, (who, work, where, bad)) in const [
      ('Dhamtari Builders', 'Road', 'Bokaro, Jharkhand', ''), ('Kurud Infra', 'Bridge', 'Patna, Bihar', ''),
      ('', 'Road', 'Kanker', 'awardee'),
    ].indexed)
      {'id': 'n$i', 'row_number': i + 2, 'status': bad.isEmpty ? 'valid' : 'flagged',
        'issues': <Json>[if (bad.isNotEmpty) {'field': bad, 'code': 'missing'}],
        'normalized': <String, dynamic>{if (who.isNotEmpty) 'awardee': who, 'project': work, 'location': where,
          'order_value_cr': [12.5, 3.2, 0.8][i]},
        'corrected': <String, dynamic>{}},
  ];
  final _given = <Json>[];

  List<Json> get _checked => [
        for (final (i, (who, by, yes)) in const [
          ('Hasdeo Earthmovers', 'Rajat Sharma', true), ('Shabari Roads', 'Farah Ali', true),
          ('Kelo Constructions', 'Sunil Dewangan', false),
        ].indexed)
          {'visitId': 'v$i', 'customerName': who, 'employeeName': by, 'visitedAt': _ago(i + 1),
            'placeName': 'Chhattisgarh', 'personMet': 'The owner', 'remarks': 'Will decide next week.',
            'gmVerificationStatus': yes ? 'approved' : 'rejected',
            'hrVerificationStatus': yes ? 'approved' : 'pending',
            'gmNote': yes ? null : 'The photo was not clear', 'flagged': false},
      ];

  /// Null when this part of the samples does not know the page either.
  dynamic get(List<String> at, Map<String, String> ask) {
    switch (at) {
      case ['admin', 'users']:
        return ask['includeInactive'] == 'false'
            ? people.where((p) => p['isActive'] == true).toList() : people;
      case ['admin', 'users', 'seats']:
        return {'used': people.where((p) => p['isActive'] == true).length, 'limit': _plan};
      case ['admin', 'users', 'activity']:
        return _did.take(int.parse(ask['limit'] ?? '50')).toList();
      case ['admin', 'users', 'role-requests']:
        return ask['status'] == null
            ? _asked : _asked.where((r) => r['status'] == ask['status']).toList();
      case ['admin', 'users', 'imports', _]:
        return _import;
      case ['admin', 'users', final id, 'memberships']:
        return _jobsOf(id);
      case ['org']:
        return {'people': [
          for (final p in people)
            if (p['isActive'] == true)
              {...p, 'departmentId': p['departmentId'] ?? switch (p['role']) {
                'finance_manager' || 'finance_executive' => 'd3',
                'sales_manager' || 'sales_executive' => 'd1', _ => null}},
        ], 'units': _units,
          'departments': _departments};
      case ['admin', 'roles']:
        return [
          for (final r in _roles)
            {...r, 'activeUserCount':
                people.where((p) => p['isActive'] == true && p['role'] == r['code']).length},
        ];
      case ['admin', 'roles', 'permissions']:
        return [
          for (final (code, kind, label, text) in _rights)
            {'code': code, 'category': kind, 'label': label, 'description': text},
        ];
      case ['admin', 'subscription']:
        return {'plan': _planOf(_plan), 'billedPlan': _planOf(30), 'nextCycleStart': _day(18),
          'plans': [for (final n in const [30, 60, 90, 120]) _planOf(n)],
          'next': _plan == 120 ? null : _planOf(_plan + 30), 'used': people.length,
          'canUpgrade': false, 'canChangePlan': true};
      case ['admin', 'usage']:
        Json line(num? n) => {'amount': n};
        return {'cycleStart': _day(-12), 'cycleEnd': _day(17), 'daysElapsed': 13, 'billingDays': 30,
          'infra': line(8363.33), 'gps': line(4333.33), 'storage': line(4333.33),
          'analytics': line(4333.33), 'playStore': line(0), 'email': line(24), 'whatsapp': line(null),
          'meetings': line(null), 'total': 21387.32};
      case ['billing', 'invoices']:
        return [
          {'id': 'i2', 'invoiceNo': 'APX-0002', 'invoiceDate': _day(-13), 'amountInr': 49300,
            'status': 'due', 'dueDate': _day(2), 'hasPdf': true},
          {'id': 'i1', 'invoiceNo': 'APX-0001', 'invoiceDate': _day(-43), 'amountInr': 49300,
            'status': 'paid', 'hasPdf': true},
        ];
      case ['billing', 'invoices', _, 'download-url']:
        return {'downloadUrl': ''};
      case ['assistant', 'admin', 'tickets']:
        return _tickets;
      case ['assistant', 'admin', 'usage']:
        return [
          for (final (i, n) in const ['Rajat Sharma', 'Meera Iyer', 'Farah Ali'].indexed)
            {'name': n, 'roleCode': i == 1 ? 'gm_sales' : 'sales_manager', 'prompts': 24 - i * 7,
              'blocked': i == 2 ? 1 : 0, 'actions': 3 - i, 'lastAt': _ago(i)},
        ];
      case ['assistant', 'admin', 'log']:
        return [
          for (final (i, (n, e, t)) in const [
            ('Rajat Sharma', 'chat', 'Which visits do I have today?'),
            ('Farah Ali', 'blocked', 'What is the salary of Meera?'),
            ('Meera Iyer', 'action_done', 'Give Rajat a task for Friday'),
          ].indexed)
            if ((ask['event'] ?? e) == e) {'name': n, 'event': e, 'promptPreview': t, 'at': _ago(i)},
        ];
      case ['assistant', 'admin', 'verify']:
        return {'intact': true, 'firstBadId': null, 'rows': 128};
      case ['test-env']:
        return {'units': _testUnits, 'people': _testers, 'datasetLoaded': _filled};
      case ['test-env', 'live-dealerships']:
        return _units;
      case ['releases']:
        return _releases;
      case ['sales', 'dashboard']:
        return _numbers(ask);
      case ['sales', 'visit-stages']:
        return _steps;
      case ['sales', 'leads', 'auto-approve']:
        return {'enabled': _auto, 'canChange': true};
      case ['sales', 'product-settings']:
        return [{'outOfRangeRule': _rule}];
      case ['sales', 'tender-imports']:
        return _lists;
      case ['sales', 'tender-imports', _, 'rows']:
        return _lines;
      case ['sales', 'visits', 'verification', _]:
        return _checked;
      case ['sales', 'visits', _, 'report-versions']:
        return const [];
      case ['hr', 'leave-balance', 'history']:
        return [
          for (final g in _given)
            if (g['who'] == ask['employeeId']) g,
          {'actorName': 'Neha Gupta', 'recordedAt': _ago(9),
            'detail': {'amount': 1, 'leaveTypeCode': 'comp_off', 'note': 'Worked on Sunday'}},
        ];
      case ['hr', 'leave-requests', 'conflicts']:
        final days = dayOf(ask['endDate']).difference(dayOf(ask['startDate'])).inDays + 1;
        final first = dayOf(ask['startDate']);
        return {'taskCount': 0, 'visitCount': [
          for (var i = 0; i < days; i++)
            ...model.eventsOn(DateTime(first.year, first.month, first.day + i)).where((e) => e.lead != null),
        ].length};
      case ['calendar', 'accounts']:
        return {'available': true, 'accounts': const []};
    }
    return null;
  }

  Json _numbers(Map<String, String> ask) {
    final small = ask.isNotEmpty || model.role.visits;
    int n(int x) => small ? (x / 3).round() : x;
    return {
      'totals': {'totalLeads': n(48), 'openLeads': n(27), 'closedWon': n(15), 'closedLost': n(6),
        'totalVisits': n(132)},
      'value': {'openCr': small ? 7.4 : 21.6, 'wonCr': small ? 3.1 : 9.2, 'staleLeads': n(3)},
      'conversion': {'overallRatePct': 31.3},
      'temperature': {'hot': n(9), 'warm': n(12), 'cold': n(6)},
      'bySource': {'team': n(33), 'tender': n(12), 'management': n(3)},
      'soldByMonth': [
        for (var i = 2; i >= 0; i--)
          {'month': isoDay(DateTime(SampleModel.today.year, SampleModel.today.month - i)).substring(0, 7),
            'units': n(12 + 2 * (2 - i)), 'amountRupees': n(12 + 2 * (2 - i)) * 5800000},
      ],
      'topModels': [
        {'model': 'Self-loading mixer', 'units': n(9)}, {'model': 'Excavator', 'units': n(5)},
      ],
      'unconvertedReasons': [
        {'reason': 'Price was too high', 'count': n(4)}, {'reason': 'Bank said no', 'count': n(2)},
      ],
      'funnel': [
        for (final (name, x) in const [('Lead given', 48), ('Visited', 41), ('Price agreed', 26),
          ('Papers ready', 18), ('Paid', 15)])
          {'label': name, 'leadsReached': n(x)},
      ],
      'byEmployee': [
        for (final (who, won, all, visits) in const [('Farah Ali', 7, 19, 52), ('Rajat Sharma', 5, 17, 46),
          ('Sunil Dewangan', 3, 12, 34)])
          {'employeeId': who, 'employeeName': who, 'closedWon': won, 'totalLeads': all, 'visits': visits},
      ],
    };
  }

  List<Json> _jobsOf(String id) => _jobs[id] ??= [
        if (people.where((p) => p['id'] == id).firstOrNull case final p?)
          {'id': _newId, 'scopeLevel': p['unitId'] == null ? 'vertical' : 'unit',
            'unitId': p['unitId'], 'unitName': p['unitName'], 'businessLine': 'dealership',
            'role': p['role'], 'roleLabel': roleName('${p['role']}'), 'isDefault': true},
      ];
  void _place(Json p, Json body) {
    if (body['common'] == true) p['unitId'] = p['unitName'] = null;
    if (body['unitId'] case final String u) {
      p['unitId'] = u;
      p['unitName'] = _by(_units, u)['name'];
    }
    for (final (k, name, from) in [('managerId', 'managerName', people),
      ('departmentId', 'departmentName', _departments)]) {
      if (!body.containsKey(k)) continue;
      final to = body[k] is String ? body[k] as String : null;
      p[k] = to;
      p[name] = to == null ? null : _by(from, to)['name'];
    }
  }

  /// Null when this part does not know what to do.
  dynamic post(List<String> at, Json body) {
    switch (at) {
      case ['admin', 'users']:
        final p = <String, dynamic>{...body, 'id': body['name'], 'isActive': true, 'lastSeenAt': null};
        _place(p, body);
        people.add(p);
        _log('user.created', '${body['name']}');
        return {'user': p, 'invite': 'sent'};
      case ['admin', 'users', 'assign-roles']:
        final all = rowsOf(body['assignments']);
        for (final a in all) {
          _by(people, '${a['userId']}')['role'] = a['role'];
        }
        return [for (final a in all) {'userId': a['userId'], 'ok': true}];
      case ['admin', 'users', 'seats', 'upgrade-request']:
        break;
      case ['admin', 'users', 'role-requests']:
        final p = _by(people, '${body['targetUserId']}');
        _asked.insert(0, {'id': _newId, 'targetUserId': p['id'], 'targetUserName': p['name'],
          'currentRole': p['role'], 'requestedRole': body['requestedRole'],
          'requestedByName': model.role.person, 'status': 'pending', 'createdAt': _ago(0)});
      case ['admin', 'users', 'role-requests', final id, 'decision']:
        final r = _by(_asked, id);
        r['status'] = body['approve'] == true ? 'approved' : 'rejected';
        r['decidedByName'] = model.role.person;
        if (body['approve'] == true) {
          _by(people, '${r['targetUserId']}')['role'] = r['requestedRole'];
        }
      case ['admin', 'users', 'imports']:
        _import = {'id': 'x1', 'fileName': body['fileName'], 'status': 'review',
          'counts': {'total': 2, 'ready': 1, 'invalid': 1, 'exists': 0, 'created': 0},
          'rows': [
            {'rowNumber': 2, 'name': 'Binod Ekka', 'status': 'ready', 'designation': 'Driver',
              'branch': 'Raipur', 'errors': const []},
            {'rowNumber': 3, 'name': 'Sarita Bara', 'status': 'invalid', 'errors': ['The email is missing']},
          ]};
        return _import;
      case ['admin', 'users', 'imports', _, 'commit']:
        people.add({'id': 'Binod Ekka', 'name': 'Binod Ekka', 'employeeId': 'HG-0141', 'role': 'pending',
          'email': 'binod.ekka@example.com', 'phone': '9400000041', 'designation': 'Driver',
          'unitId': 'u1', 'unitName': 'Raipur', 'isActive': true, 'lastSeenAt': null});
        _import = {..._import!, 'status': 'completed',
          'counts': {'total': 2, 'ready': 0, 'invalid': 1, 'exists': 0, 'created': 1},
          'rows': [
            {...rowsOf(_import!['rows']).first, 'status': 'created'}, rowsOf(_import!['rows']).last,
          ]};
      case ['admin', 'users', final id, 'memberships']:
        final unit = body['unitId'] == null ? null : _by(_units, '${body['unitId']}');
        _jobsOf(id).add({...body, 'id': _newId, 'unitName': unit?['name'], 'isDefault': false,
          'roleLabel': roleName('${body['role']}')});
      case ['admin', 'users', final id, 'deactivate' || 'reactivate']:
        final p = _by(people, id);
        p['isActive'] = at.last == 'reactivate';
        _log('user.${at.last}d', '${p['name']}');
      case ['admin', 'users', _, 'resend-invite'] || ['admin', 'users', _, 'email', 'request']:
        break;
      case ['admin', 'users', final id, 'email', 'confirm']:
        _by(people, id)['lastSeenAt'] = _ago(0);
      case ['admin', 'users', final id, 'email']:
        _by(people, id)['email'] = body['email'];
      case ['org', 'units']:
        final id = _newId;
        _units.add({'id': id, 'name': body['name'], 'businessLine': body['businessLine']});
        for (final d in body['divisions'] as List? ?? const []) {
          _departments.add({'id': _newId, 'name': d, 'unitId': id});
        }
        _log('unit.created', '${body['name']}');
      case ['org', 'departments']:
        _departments.add({'id': _newId, 'name': body['name'], 'unitId': null});
      case ['org', 'units', final id, 'departments']:
        _departments.add({'id': _newId, 'name': body['name'], 'unitId': id});
      case ['admin', 'roles']:
        _roles.add({...body, 'code': _newId, 'isSystem': false, 'isActive': true});
      case ['test-env', 'units']:
        _testUnits.add({'id': _newId, 'name': 'TEST ${body['name']}', 'people': 0, 'machines': 0});
      case ['test-env', 'units', final id, 'copy-machines']:
        _by(_testUnits, id)['machines'] = 24;
      case ['test-env', 'datasets', _]:
        _filled = true;
        _testUnits.add({'id': _newId, 'name': 'TEST Bilaspur', 'people': 6, 'machines': 12});
        _testers.add({'id': _newId, 'name': 'Test Manager', 'roleLabel': 'GM - Sales', 'email': '',
          'unitName': 'TEST Bilaspur', 'kind': 'normal', 'active': true, 'standIn': true});
      case ['test-env', 'people']:
        _testers.add({...body, 'id': _newId, 'roleLabel': roleName('${body['role']}'), 'active': true,
          'standIn': false,
          'unitName': _testUnits.where((u) => u['id'] == body['unitId']).firstOrNull?['name']});
      case ['releases']:
        final n = rowsOf(_releases['testing']).length + rowsOf(_releases['earlier']).length + 2;
        (_releases['testing'] as List).insert(0, {'version': body['major'] == true ? 'V2.001' : 'V1.00$n',
          'title': body['title'], 'switches': <Json>[]});
      case ['releases', 'switch-back']:
        final before = (_releases['earlier'] as List).removeAt(0);
        (_releases['testing'] as List).insert(0, _releases['live']);
        _releases['live'] = before;
      case ['releases', final v, 'switches']:
        final r = rowsOf(_releases['testing']).firstWhere((r) => r['version'] == v);
        (r['switches'] as List).add({...body, 'onForEveryone': false});
      case ['releases', final v, 'roll-out']:
        final testing = _releases['testing'] as List;
        final r = testing.firstWhere((r) => r['version'] == v) as Json;
        testing.remove(r);
        (_releases['earlier'] as List).insert(0, _releases['live']);
        _releases['live'] = {...r, 'rolledOutAt': _ago(0),
          'switches': [for (final s in rowsOf(r['switches'])) {...s, 'onForEveryone': true}]};
      case ['sales', 'visit-stages']:
        for (final (i, s) in rowsOf(body['stages']).indexed) {
          _steps[i].addAll(s);
        }
      case ['sales', 'product-settings']:
        _rule = '${body['outOfRangeRule']}';
      case ['sales', 'tender-imports'] || ['sales', 'customer-imports']:
        _lists.insert(0, {'id': _newId, 'original_filename': body['originalFilename'],
          'status': 'review', 'target': at.last.split('-').first, 'remaining_rows': 3, 'created_at': _ago(0)});
        return {'importId': _lists.first['id'], 'totalRows': 3, 'flaggedRows': 1};
      case ['sales', 'tender-imports' || 'customer-imports', _, 'commit']:
        final only = body['selectedRowIds'] as List?;
        final good = _lines.where((l) => (l['status'] == 'valid' || l['status'] == 'fixed') &&
            (only == null || only.contains(l['id']))).toList();
        for (final l in good) {
          l['status'] = 'committed';
        }
        if (body['discardRemaining'] == true) {
          _lines.removeWhere((l) => l['status'] != 'committed');
        }
        return {'committed': good.length, 'duplicatesSkipped': 0};
      case ['sales', 'monthly-targets', 'bulk'] || ['sales', 'customer-sales', 'register']:
        final n = rowsOf(body['rows']).length;
        return {'problems': const [], 'applied': n, 'newSales': n, 'newCustomers': n,
          'existingCustomers': 0, 'alreadyLoaded': 0};
      case ['sales', 'team-users', 'bulk']:
        final more = rowsOf(body['users']);
        people.addAll([
          for (final r in more) {...r, 'id': r['name'], 'isActive': true, 'lastSeenAt': null},
        ]);
        return {'created': more.length, 'duplicatesSkipped': 0};
      case ['sales', 'team-users']:
        final p = <String, dynamic>{...body, 'id': body['name'], 'isActive': true, 'lastSeenAt': null};
        people.add(p);
      case ['sales', 'team-users', final id, 'deactivate']:
        _by(people, id)['isActive'] = false;
      case ['sales', 'customers', 'seed-from-tenders']:
        return {'created': 2, 'alreadyExisted': 1};
      case ['sales', 'visits', _, 'reopen-report'] || ['calendar', 'google', 'connect'] ||
            ['sales', 'customers', 'from-tender']:
        break;
      case ['hr', 'leave-balance', 'override-bulk']:
        _given.insert(0, {'who': body['employeeId'], 'actorName': model.role.person,
          'recordedAt': _ago(0), 'detail': {'reason': body['reason']}});
      default:
        return null;
    }
    return {};
  }

  bool patch(List<String> at, Json body) {
    switch (at) {
      case ['admin', 'users', final id, 'memberships', final job]:
        for (final j in _jobsOf(id)) {
          j['isDefault'] = j['id'] == job;
        }
      case ['admin', 'users', final id]:
        final p = _by(people, id);
        for (final k in const ['name', 'phone', 'location', 'role']) {
          if (body[k] != null) p[k] = body[k];
        }
        _place(p, body);
      case ['admin', 'roles', final code]:
        _roles.firstWhere((r) => r['code'] == code).addAll(body);
      case ['assistant', 'admin', 'tickets', final id]:
        _by(_tickets, id).addAll({'status': body['status'], 'adminNote': body['note']});
      case ['sales', 'leads', 'auto-approve']:
        _auto = body['enabled'] == true;
      case ['sales', 'tender-imports', 'rows', final id]:
        final l = _by(_lines, id);
        if (body['discard'] == true) {
          _lines.remove(l);
        } else {
          (l['corrected'] as Json).addAll(body['corrected'] as Json);
          l['status'] = 'fixed';
          (l['issues'] as List).clear();
        }
      default:
        return false;
    }
    return true;
  }

  void put(List<String> at, Json body) {
    if (at case ['admin', 'subscription', 'plan']) _plan = body['people'] as int;
  }

  void delete(List<String> at) {
    switch (at) {
      case ['admin', 'users', final id, 'memberships', final job]:
        _jobsOf(id).removeWhere((j) => j['id'] == job);
      case ['admin', 'roles', final code]:
        _roles.removeWhere((r) => r['code'] == code);
      case ['test-env', 'people', final id]:
        _testers.removeWhere((p) => p['id'] == id);
      case ['sales', 'tender-imports', final id]:
        _lists.removeWhere((l) => l['id'] == id);
    }
  }
}
