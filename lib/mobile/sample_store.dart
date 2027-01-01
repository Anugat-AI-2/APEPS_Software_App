import 'dart:typed_data';

import 'dates.dart';
import 'jobs.dart';
import 'sample_admin.dart';
import 'sample_data.dart';
import 'store.dart';
import 'task_words.dart';

/// Stands in for the server in the samples: the same questions and the same
/// shapes, with made-up answers that are kept until the app is closed.
class SampleStore implements Store {
  SampleStore(this.model);
  final SampleModel model;
  late final _admin = SampleAdmin(model, [for (final s in _all) _person(s)]);
  int _made = 0;
  String get _newId => 'new-${++_made}';
  static String _day(int days) => isoDay(SampleModel.inDays(days));
  static String _ago(int days, [int hour = 10]) =>
      SampleModel.inDays(-days).add(Duration(hours: hour)).toIso8601String();

  static const _codes = {
    'Sales Manager': 'sales_manager', 'Sales Coordinator': 'sales_executive',
    'GM - Sales': 'gm_sales', 'Finance Manager': 'finance_manager',
    'Finance Executive': 'finance_executive', 'HR & Admin Manager': 'hr_manager',
    'Managing Director / CEO': 'ceo',
  };
  static String _manager(String name, String job) => switch (job) {
        'Managing Director / CEO' => '',
        'Sales Manager' || 'Sales Coordinator' => 'Meera Iyer',
        'Finance Executive' => 'Vikram Jain',
        'GM - Sales' || 'Finance Manager' || 'HR & Admin Manager' => 'Arvind Mehta',
        _ => 'Neha Gupta',
      };
  static const _all = [
    Staff('Arvind Mehta', 'Managing Director / CEO', 'Head office'),
    Staff('Neha Gupta', 'HR & Admin Manager', 'Head office'),
    ...staff,
  ];

  late final notifications = <Json>[
    _note('task.assigned', 'New task for you', 'Meera gave you: Send machine photos.',
        0, 'task'),
    _note('visit.hr_approved', 'Your visit counts now',
        'HR approved your visit to Hasdeo Earthmovers.', 0, 'visit'),
    _note('leave.gm_approved', 'Leave: your manager said yes', 'It is with HR now.', 1,
        'leave', read: true),
  ];
  Json _note(String event, String title, String text, int days, String kind,
          {bool read = false}) =>
      {'id': _newId, 'eventType': event, 'title': title, 'message': text,
        'category': kind, 'occurredAt': _ago(days, 8), 'read': read, 'subject': {'kind': kind, 'id': title}};

  final _questions = <Json>[];

  /// What the samples keep of a task beside its row on the phone.
  final _more = <String, Json>{};

  /// Work given to others, by whoever is looking.
  late final _gave = <Json>[
    for (final (i, (who, what, days, status, about)) in const [
      ('Rajat Sharma', '[Urgent] Send machine photos to Mahanadi Infra', -1, 'in_progress',
          'Customer / Company: Mahanadi Infra\n\nTwo photos of the mixer, from the front and the side.'),
      ('Vikram Jain', '[High] Send the invoice to Shabari Roads', -2, 'assigned',
          'Customer / Company: Shabari Roads'),
      ('Farah Ali', 'Call the bank about the loan', 0, 'assigned', null),
      ('Sunil Dewangan', 'Collect the signed papers', 3, 'in_review', null),
      ('Rajat Sharma', '[Low] Tidy the display yard', -6, 'closed', null),
    ].indexed)
      {'id': 'late-$i', 'title': what, 'description': about, 'assigneeId': who, 'assigneeName': who,
        'status': status, 'deadlineDate': _day(days), 'deadlineTime': null},
  ];
  Json? _gaveOf(String id) => _gave.where((t) => t['id'] == id).firstOrNull;
  Json _gaveNow(Json t) => {
        ...t, 'assignerId': model.personId, 'assignerName': model.role.person,
        'isSelfAssigned': false,
        'isOverdue': !taskOver(t['status']) && t['deadlineDate'] != null &&
            dayOf(t['deadlineDate']).isBefore(SampleModel.today),
        'progressPct': t['status'] == 'closed' ? 100 : _progress[t['id']]?.first['percent'],
        'canReportProgress': false,
        'allowedTransitions': switch (t['status']) {
          'closed' => const ['in_progress'],
          'cancelled' => const <String>[],
          'in_review' => const ['closed', 'in_progress', 'cancelled'],
          _ => const ['cancelled', 'delayed'],
        }};
  final _progress = <String, List<Json>>{};
  final _targets = <String, Json>{};
  var _tiers = <Json>[
    {'label': '1 to 3 machines', 'min_units': 1, 'max_units': 3, 'incentive_per_unit': 5000},
    {'label': '4 or more', 'min_units': 4, 'max_units': null, 'incentive_per_unit': 8000},
  ];
  late final _prices = {
    for (final (i, e) in machinePrices.entries.indexed)
      e.key: [_price(e.value, 'Price sheet', 40 + i)],
  };
  Json _price(int price, String note, int days) => {
        'standardPrice': price, 'minPrice': price * 95 ~/ 100, 'maxPrice': price * 108 ~/ 100,
        'insuranceAmount': price * 12 ~/ 1000, 'registrationAmount': 45000,
        'validFrom': _day(-days), 'note': note, 'setByName': 'Meera Iyer', 'setAt': _ago(days),
      };
  late final _gst = <Json>[
    {'ratePercent': 18, 'validFrom': _day(-90), 'changedByName': 'Vikram Jain',
      'reason': 'Current rate'},
  ];
  late final _customers = <Json>[
    _customer('Hasdeo Earthmovers', 'Korba', 'Rakesh Sinha', 'Excavator', 2, 12400000, 70),
    _customer('Tandula Mines', 'Balod', 'Hari Sahu', 'Drill rig', 1, 18500000, 130),
    _customer('Arpa Aggregates', 'Bilaspur', 'Deepa Rao', 'Crusher plant', 1, 24000000, 210),
    _customer('Shabari Roads', 'Sukma', 'Nandini Kashyap', 'Self-loading mixer', 3, 11100000, 24),
  ];
  Json _customer(String name, String place, String who, String model, int count, int paid,
          int days) =>
      {'id': name, 'name': name, 'district': place, 'contactPerson': who, 'contactNo': null,
        'machines': count, 'totalAmount': paid, 'lastModel': model,
        'lastInvoiceDate': _day(-days), 'models': [model]};
  late final _tenders = <Json>[
    _tender('Road widening, Dhamtari', 'Public Works', 'Dhamtari Road Builders', 'Dhamtari', 42),
    _tender('Canal lining, Mahasamund', 'Water Resources', 'Mahanadi Infra', 'Mahasamund', 18,
        known: true),
    _tender('Village road, Kanker', 'Rural Works', 'Kanker Infra', 'Kanker', 6.2),
  ];
  Json _tender(String title, String office, String winner, String place, num value,
          {bool known = false}) =>
      {'id': _newId, 'title': title, 'division': office, 'awardee': winner, 'location': place,
        'project': title.split(',').first.split(' ').first.toUpperCase(), 'order_value_cr': value, 'order_date': _day(-9), 'contact_person': null,
        'contact_no': null, 'is_existing_customer': known, 'lead_id': null,
        'lead_assigned_to': null};
  late final _papers = <Json>[
    for (final d in model.deals)
      {'id': d.customer, 'lead_id': d.customer, 'lead_status': 'finance_handoff',
        'bank_reference_number': null, 'closed_at': null, 'customer_name': d.customer, 'dealership': d.dealership,
        'deal_value': '${d.price}', 'paperwork_status': 'pending', 'registration_number': null,
        'invoice_number': null, 'payment_status': d.received >= d.price && d.price > 0
            ? 'payment_received' : 'pending', 'sales_employee_name': d.by},
  ];
  final _leaveTypes = <Json>[
    {'code': 'cl', 'label': 'Casual leave', 'annualEntitlement': 12},
    {'code': 'sl', 'label': 'Sick leave', 'annualEntitlement': 8},
    {'code': 'el', 'label': 'Earned leave', 'annualEntitlement': 15},
    {'code': 'comp_off', 'label': 'Comp off', 'annualEntitlement': null},
  ];
  final _shifts = <Json>[
    {'id': 'office', 'label': 'Office', 'startTime': '09:30', 'endTime': '18:30', 'graceMinutes': 10},
    {'id': 'workshop', 'label': 'Workshop', 'startTime': '08:00', 'endTime': '17:00', 'graceMinutes': 15},
  ];
  final _paused = <String>{};
  final _extra = <String, num>{};
  final _corrections = <Json>[];
  final _own = <Json>[];

  Json _person(Staff s) => {
        'id': s.name, 'employee_id': 'HG-0000', 'name': s.name, 'email': null, 'phone': null,
        'role_code': _codes[s.job] ?? s.job, 'role': _codes[s.job] ?? s.job,
        'unit_name': s.place, 'unitName': s.place, 'location': s.place,
        'managerId': _manager(s.name, s.job), 'managerName': _manager(s.name, s.job),
        'isActive': true,
      };

  List<Json> _month(int year, int month) {
    final last = DateTime(year, month + 1, 0).day, today = SampleModel.today;
    return [
      for (var d = 1; d <= last; d++)
        if (!DateTime(year, month, d).isAfter(today))
          {'id': isoDay(DateTime(year, month, d)), 'workDate': isoDay(DateTime(year, month, d)),
            'absenceCode': SampleModel.isDayOff(DateTime(year, month, d)) || d == 26
                ? 'HLD' : d == 9 ? 'SL' : d == 17 ? null : 'PP',
            'isLate': d == 12, 'leaveStatus': 'not_applicable'},
    ];
  }

  @override
  Future<Uint8List> file(String path) async => Uint8List(0);

  @override
  Future<dynamic> get(String path) async {
    final uri = Uri.parse(path), at = uri.pathSegments, ask = uri.queryParameters;
    int part(String name) => int.parse(ask[name]!);
    switch (at) {
      case ['auth', 'me']:
        final r = model.role;
        return {'userId': r.person, 'name': r.person, 'employeeId': 'HG-0000', 'email': null,
          'phone': null, 'location': r.place, 'managerName': _manager(r.person, r.label),
          'memberships': [{'unitName': r.place, 'roleLabel': r.label}]};
      case ['notifications']:
        return {'rows': notifications,
          'unreadCount': notifications.where((n) => n['read'] != true).length};
      case ['tasks', 'assignees']:
        return [
          for (final s in _all)
            if (s.name != model.role.person)
              {'userId': s.name, 'name': s.name, 'roleCode': _codes[s.job] ?? s.job},
        ];
      case ['tasks']:
        return {'rows': [
          if (ask['view'] == 'assigned_to_me')
            for (final t in model.tasks) await get('/tasks/${Uri.encodeComponent(t.id)}')
          else
            for (final t in _gave) _gaveNow(t),
        ]};
      case ['tasks', final id, 'events'] when _gaveOf(id) != null:
        return [{'fromStatus': null, 'toStatus': 'assigned', 'actorName': model.role.person,
          'note': null, 'recordedAt': _ago(4)}, ..._happened(id)];
      case ['tasks', final id, 'events']:
        return [{'fromStatus': null, 'toStatus': 'assigned', 'actorName': 'Meera Iyer',
          'note': null, 'recordedAt': _ago(2)},
          if (_task(id).done)
            {'fromStatus': 'in_progress', 'toStatus': 'closed', 'actorName': model.role.person,
              'note': null, 'recordedAt': _ago(0)},
          ..._happened(id)];
      case ['tasks', final id, 'progress']:
        return _progress[id] ?? const [];
      case ['tasks', final id] when _gaveOf(id) != null:
        return _gaveNow(_gaveOf(id)!);
      case ['tasks', final id]:
        final t = _task(id), last = _progress[id]?.first, own = t.from == 'Added by you';
        return {'id': id, 'title': TaskWords(t.title, priority: t.priority).asTitle,
          'description': null, 'assignerId': own ? model.personId : t.from,
          ...?_more[id],
          'status': t.done ? 'closed' : _more[id]?['status'] ?? (last == null ? 'assigned' : 'in_progress'),
          'assigneeName': model.role.person, 'assignerName': t.from.replaceFirst('From ', ''),
          'isSelfAssigned': t.from == 'Added by you', 'isOverdue': t.group == TaskGroup.late,
          'due': t.due, 'progressPct': t.done ? 100 : last?['percent'],
          'allowedTransitions': t.done ? const [] : const ['closed', 'delayed'],
          'canReportProgress': !t.done};
      case ['sales', 'leads', 'classify']:
        final old = _customers.where((c) =>
            '${c['name']}'.toLowerCase() == ask['name']!.toLowerCase()).firstOrNull;
        return {'kind': old == null ? 'new' : 'existing', 'purchases': old?['machines']};
      case ['sales', 'leads', final id, 'history']:
        final bought = _customers.where((c) => c['name'] == id).firstOrNull;
        return {
          'customer': bought == null ? null : {'name': id, 'since': bought['lastInvoiceDate']},
          'summary': {'machines': bought?['machines'] ?? 0,
            'totalAmount': bought?['totalAmount'] ?? 0},
          'purchases': bought == null ? const [] : _sales(bought),
          'leads': const []};
      case ['sales', 'monthly-targets']:
        final start = DateTime(part('year'), part('month'));
        final all = [
          for (final (i, s) in staff.where((s) => s.job == 'Sales Manager').indexed)
            for (var n = 0; n < int.parse(ask['months'] ?? '1'); n++)
              if (DateTime(start.year, start.month + n) case final m)
                {'employeeId': s.name, 'employeeName': s.name, 'unitsTarget': 5, 'visitsTarget': 20,
                  'year': m.year, 'month': m.month,
                  'isSet': true, 'achievedUnits': [3, 5, 1][i], 'achievedVisits': [14, 17, 8][i],
                  ...?_targets['${s.name} ${m.year} ${m.month}']},
        ];
        return model.role.visits
            ? all.where((t) => t['employeeId'] == model.role.person).toList() : all;
      case ['sales', 'team-users']:
        return [for (final s in staff) if (s.job.contains('Sales')) _person(s)];
      case ['sales', 'incentive-tiers']:
        return _tiers;
      case ['sales', 'incentives']:
        return [
          {'employee_name': 'Rajat Sharma', 'sale_value': '3700000', 'incentive_earned': '5000',
            'status': 'pending', 'date_earned': _day(-6)},
        ];
      case ['sales', 'products']:
        return [
          for (final e in _prices.entries)
            if (ask['includeInactive'] == 'true' || !_paused.contains(e.key))
            {'id': e.key, 'name': e.key, 'category': e.key, 'version': null,
              'isActive': !_paused.contains(e.key),
              'imageUrl': null, 'price': e.value.first},
        ];
      case ['sales', 'leads', final id] when id != 'auto-approve':
        final l = model.leadCalled(id);
        return {
          'title': l.about.isEmpty ? l.customer : l.about, 'customerName': l.customer, 'contactPerson': l.contact,
          'contactNo': l.phone ?? '9400000000', 'town': l.place, 'pincode': '495001',
          'district': 'Ranchi', 'latitude': 23.3, 'longitude': 85.3, 'customerKind': 'new',
          'estimatedValue': '${l.lakh / 100}',
          'machines': [
            for (final w in l.wants)
              {'modelId': w.model, 'quantity': w.count, 'expectedPrice': w.price},
          ],
        };
      case ['sales', 'products', final id, 'price-history']:
        return _prices[id]!;
      case ['sales', 'gst-rates']:
        return _gst;
      case ['sales', 'customer-directory']:
        return _customers;
      case ['sales', 'customers', final id]:
        return _customers.firstWhere((c) => c['id'] == id);
      case ['sales', 'customers', final id, 'sales']:
        return _sales(_customers.firstWhere((c) => c['id'] == id));
      case ['sales', 'tenders']:
        return {'rows': _tenders, 'total': _tenders.length};
      case ['sales', 'finance', 'tickets']:
        return _papers;
      case ['hr', 'onboarding', 'documents'] when ask['queue'] == 'decided':
        return [
          for (final (i, d) in const [('aadhaar', 'verified'), ('pan', 'rejected')].indexed)
            {'id': '$i', 'employeeName': 'Nitin Verma', 'employeeCode': 'HG-0042',
              'employeeUnit': 'Raipur', 'docType': d.$1, 'status': d.$2, 'verifiedAt': _ago(3 + i),
              'rejectionReason': i == 1 ? 'Not clear' : null},
        ];
      case ['hr', 'attendance']:
        return _month(part('year'), part('month'));
      case ['hr', 'leave-balance']:
        num more(String code) => _extra['${ask['employeeId']} $code'] ?? 0;
        return [
          {'code': 'cl', 'label': 'Casual leave', 'annualEntitlement': 12,
            'balance': 5 + more('cl'), 'takenDays': 7},
          {'code': 'sl', 'label': 'Sick leave', 'annualEntitlement': 8, 'balance': 3 + more('sl'), 'takenDays': 5},
        ];
      case ['hr', 'leave-requests']:
        return [
          if (model.leaveAsked[model.role] case final asked?)
            {'leaveType': 'cl', 'startDate': _day(1), 'endDate': _day(1), 'reason': asked,
              'gmApprovalStatus': 'pending', 'hrApprovalStatus': 'pending'},
          {'leaveType': 'sl', 'startDate': _day(-20), 'endDate': _day(-20), 'reason': 'Fever',
            'gmApprovalStatus': 'approved', 'hrApprovalStatus': 'approved'},
        ];
      case ['hr', 'regularisation-requests']:
        return _corrections;
      case ['hr', 'leave-types']:
        return _leaveTypes;
      case ['hr', 'shifts']:
        return _shifts;
      case ['hr', 'admin', 'employees']:
        return [for (final s in _all) _person(s)];
      case ['hr', 'admin', 'employees', _, 'documents']:
        return {'leaveRequests': [
          {'leave_type': 'cl', 'start_date': _day(-15), 'end_date': _day(-14),
            'reason': 'Family work', 'gm_approval_status': 'approved',
            'hr_approval_status': 'approved'},
        ]};
      case ['hr', 'onboarding', 'documents']:
        return _own;
      case ['assistant', 'help', 'mine']:
        return _questions;
      case ['resources', 'videos']:
        return const [
          {'title': 'How Sales works', 'description': 'Leads, visits, quotations and targets.', 'url': ''},
          {'title': 'How Finance works', 'description': 'Payments, invoices and paperwork.', 'url': ''},
          {'title': 'How HR works', 'description': 'Attendance, leave and joining papers.', 'url': ''},
        ];
    }
    return _admin.get(at, ask) ?? (throw ApiProblem('The samples have nothing at $path.'));
  }

  List<Json> _happened(String id) => rowsOf(_more[id]?['events']);
  void _happens(String id, Json body) => ((_more[id] ??= {})['events'] ??= <Json>[]).add({
        'fromStatus': 'assigned', 'toStatus': body['status'], 'note': body['note'],
        'actorName': model.role.person, 'recordedAt': _ago(0)});

  /// A row in the task list, made again from what was written.
  TaskItem _written(Json t, String from, [String? id]) {
    final day = t['deadlineDate'] == null ? null : dayOf(t['deadlineDate']);
    final today = day == SampleModel.today;
    return TaskItem(t['title'] as String, from,
        day == null ? 'No date' : [today ? 'Today' : shortDate(day), ?t['deadlineTime']].join(', '),
        today ? TaskGroup.today : TaskGroup.later, null, id)
      ..customer = TaskWords.read('', t['description']).customer;
  }

  TaskItem _task(String id) => model.tasks.firstWhere((t) => t.id == id,
      orElse: () => throw const ApiProblem('This task is not here any more.'));
  List<Json> _sales(Json c) => [
        {'modelName': c['lastModel'], 'invoiceDate': c['lastInvoiceDate'],
          'amount': c['totalAmount'], 'invoiceNo': 'HG/118', 'district': c['district'],
          'leadId': model.leads.where((l) => l.customer == c['name']).firstOrNull?.id},
      ];

  @override
  Future<dynamic> post(String path, [Json body = const {}]) async {
    switch (Uri.parse(path).pathSegments) {
      case ['notifications', 'read-all']:
        for (final n in notifications) {
          n['read'] = true;
        }
      case ['notifications', final id, 'read']:
        notifications.firstWhere((n) => n['id'] == id)['read'] = true;
      case ['tasks']:
        final to = body['assigneeId'];
        if (to != null && to != model.role.person) {
          _gave.insert(0, {...body, 'id': _newId, 'assigneeName': to, 'status': 'assigned'});
          return {};
        }
        final t = _written(body, 'Added by you');
        model.tasks.add(t);
        _more[t.id] = {...body};
      case ['tasks', final id, 'progress']:
        (_progress[id] ??= []).insert(0, {...body, 'reportedByName': model.role.person,
          'reportedAt': _ago(0)});
      case ['meetings']:
        final time = '${body['time'] ?? ''}'.split(RegExp('[: ]'));
        model.events.add(DayEvent(dayOf(body['date']),
            time.length < 3 ? -1 : (int.parse(time[0]) % 12 + (time[2] == 'PM' ? 12 : 0)) * 60 +
                int.parse(time[1]),
            body['title'] as String, '${body['location'] ?? body['agenda'] ?? 'Meeting'}',
            meeting: {...body, 'id': _newId, 'attendees': body['attendees'] ?? const []}));
      case ['sales', 'leads']:
        final machines = rowsOf(body['machines']);
        final cr = numOf(body['estimatedValue']);
        model.leads.add(Lead(
            customer: body['customerName'] as String,
            contact: '${body['contactPerson']}', place: '${body['town']}',
            machine: machineText([
              for (final m in machines) QuoteLine('${m['modelId']}', m['quantity'] as int, null),
            ]),
            value: shortRupees(cr * 1e7), lakh: (cr * 100).round(), step: LeadStep.intro,
            need: LeadNeed.bookVisit, next: 'Needs a visit booked')
          ..addedBy = model.role.person
          ..about = body['title'] == body['customerName'] ? '' : '${body['title']}');
      case ['sales', 'leads', 'assign']:
        final t = _tenders.firstWhere((t) => t['id'] == body['tenderId']);
        t['lead_id'] = _newId;
        t['lead_assigned_to'] = body['assignedTo'];
      case ['sales', 'leads', _, 'reassign']:
        break;
      case ['sales', 'monthly-targets']:
        final key = '${body['employeeId']} ${body['year']} ${body['month']}';
        _targets[key] = {'unitsTarget': body['unitsTarget'], 'visitsTarget': body['visitsTarget']};
      case ['sales', 'incentive-tiers']:
        _tiers = [
          for (final t in rowsOf(body['tiers']))
            {'label': t['label'], 'min_units': t['minUnits'], 'max_units': t['maxUnits'],
              'incentive_per_unit': t['incentivePerUnit']},
        ];
      case ['sales', 'products', final id, 'price']:
        _prices[id]!.insert(0, {...body, 'setByName': model.role.person});
        if (!dayOf(body['validFrom']).isAfter(SampleModel.today)) {
          model.prices[id] = body['standardPrice'] as int;
        }
      case ['sales', 'products']:
        _prices['${body['name']}'] = [_price(1000000, 'First price', 0)];
      case ['sales', 'products', 'bulk']:
        final all = rowsOf(body['products']);
        for (final p in all) {
          _prices['${p['name']}'] ??= [_price(1000000, 'First price', 0)];
        }
        return {'created': all.length, 'skipped': 0};
      case ['sales', 'products', _, 'image']:
        break;
      case ['sales', 'products', final id, 'active']:
        body['isActive'] == true ? _paused.remove(id) : _paused.add(id);
      case ['sales', 'visits', _, 'report']:
        break;
      case ['sales', 'visits', final id, 'cancel']:
        final l = model.leadCalled(id);
        model.events.removeWhere((e) => e.lead == l && !e.done);
        l
          ..need = LeadNeed.bookVisit
          ..next = 'Needs a visit booked';
      case ['hr', 'leave-balance', 'grant']:
        final key = '${body['employeeId']} ${body['leaveTypeCode']}';
        _extra[key] = (_extra[key] ?? 0) + numOf(body['amount']);
      case ['sales', 'gst-rates']:
        _gst.insert(0, {...body, 'changedByName': model.role.person});
      case ['sales', 'customers']:
        _customers.add({...body, 'id': body['name'], 'name': body['name'], 'district': body['location'],
          'contactPerson': body['contactPerson'], 'contactNo': body['contactNo'], 'machines': 0,
          'totalAmount': 0, 'lastModel': null, 'lastInvoiceDate': null});
      case ['sales', 'tenders']:
        _tenders.insert(0, {...body, 'id': _newId, 'is_existing_customer': false, 'lead_id': null});
      case ['sales', 'finance', 'tickets', final id, 'paperwork']:
        _papers.firstWhere((p) => p['id'] == id).addAll({
          'paperwork_status': body['paperworkStatus'],
          'registration_number': body['registrationNumber'],
          'invoice_number': body['invoiceNumber'],
        });
      case ['sales', 'finance', 'tickets', final id, 'payment']:
        _papers.firstWhere((p) => p['id'] == id).addAll({
          'payment_status': 'payment_received',
          'bank_reference_number': body['bankReferenceNumber'],
        });
      case ['sales', 'finance', 'tickets', final id, 'reconcile']:
        _papers.firstWhere((p) => p['id'] == id)
            .addAll({'payment_status': 'reconciled', 'closed_at': _ago(0)});
      case ['sales', 'leads', _, 'visit-stages', _]:
        break;
      case ['hr', 'leave-types', 'entitlement']:
        _leaveTypes.firstWhere((t) => t['code'] == body['leaveTypeCode'])['annualEntitlement'] =
            body['annualEntitlement'];
      case ['hr', 'shifts']:
        _shifts.add({...body, 'id': _newId});
      case ['hr', 'regularisation-requests']:
        _corrections.insert(0, {...body, 'days': body['dayIds'], 'status': 'pending'});
      case ['hr', 'onboarding', 'documents']:
        _own
          ..removeWhere((p) => p['docType'] == body['docType'])
          ..add({...body, 'id': body['docType'], 'status': 'uploaded'});
      case ['assistant', 'chat']:
        return {'reply': _answer('${body['message']}'), 'source': 'Sample answer',
          'actions': const []};
      case ['assistant', 'help']:
        _questions.insert(0, {'message': body['message'], 'status': 'open', 'adminNote': null,
          'createdAt': _ago(0)});
      default:
        return _admin.post(Uri.parse(path).pathSegments, body) ??
            (throw ApiProblem('The samples cannot do $path.'));
    }
    return {};
  }

  String _answer(String question) {
    final q = question.toLowerCase();
    if (q.contains('task')) return 'You have ${model.openTasks} tasks to do, ${model.lateTasks} of them late.';
    if (q.contains('visit')) {
      final n = model.eventsOn(SampleModel.today).where((e) => e.lead != null).length;
      return 'You have $n visits today.';
    }
    if (q.contains('leave')) return 'You have ${model.leaveLeft?.round()} leave days left.';
    return 'In the samples I can answer about tasks, visits and leave. '
        'With the server I can answer about all your work.';
  }

  @override
  Future<dynamic> patch(String path, Json changes) async {
    final body = {
      for (final e in changes.entries) e.key: e.value is Cleared ? null : e.value,
    };
    if (_admin.patch(Uri.parse(path).pathSegments, body)) return {};
    if (Uri.parse(path).pathSegments case ['tasks', final id, 'status']) {
      _happens(id, body);
      if (_gaveOf(id) case final t?) {
        t['status'] = body['status'];
      } else {
        _task(id).done = body['status'] == 'closed';
        _more[id]!['status'] = body['status'];
      }
    } else if (Uri.parse(path).pathSegments case ['tasks', final id]) {
      if (_gaveOf(id) case final t?) {
        t.addAll(body);
      } else {
        final old = _task(id), all = {...await get('/tasks/${Uri.encodeComponent(id)}') as Json, ...body};
        model.tasks[model.tasks.indexOf(old)] = _written(all, old.from, id);
        (_more[id] ??= {}).addAll(body);
      }
    } else if (Uri.parse(path).pathSegments case ['meetings', final id]) {
      model.events.removeWhere((e) => e.meeting?['id'] == id);
      if (body['status'] != 'CANCELLED') await post('/meetings', body);
    } else if (Uri.parse(path).pathSegments case ['sales', 'customers', final id]) {
      _customers.firstWhere((c) => c['id'] == id).addAll({
        ...body, if (body['location'] != null) 'district': body['location'],
      });
    } else if (Uri.parse(path).pathSegments case ['sales', 'leads', final id]) {
      model.changeLead(id, body);
    } else if (Uri.parse(path).pathSegments case ['sales', 'tenders', final id]) {
      _tenders.firstWhere((t) => t['id'] == id).addAll(body);
    }
    return {};
  }

  @override
  Future<dynamic> put(String path, Json body) async {
    _admin.put(Uri.parse(path).pathSegments, body);
    return {};
  }

  @override
  Future<dynamic> delete(String path) async {
    if (Uri.parse(path).pathSegments case ['notifications', final id]) {
      notifications.removeWhere((n) => n['id'] == id);
    } else if (path.startsWith('/hr/onboarding')) {
      _own.removeWhere((p) => path.endsWith('${p['id']}'));
    } else if (Uri.parse(path).pathSegments case ['sales', 'products', final id]) {
      _prices.remove(id);
    } else {
      _admin.delete(Uri.parse(path).pathSegments);
    }
    return {};
  }

  @override
  Future<String> sendFile(String place, Json ask, String type, Uint8List bytes) async => 'sample';
}
