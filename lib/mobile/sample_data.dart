import 'package:flutter/material.dart';

import 'dates.dart';
import 'roles.dart';
import 'theme.dart';

/// Made-up data for the design samples. Nothing here is a real customer, and
/// nothing is sent anywhere. The finished app reads the same shapes from the
/// APEPS server.

/// The website's four selling stages. The GM can rename them, so the finished
/// app must read these names from the server.
enum LeadStep {
  intro('Intro & quote'),
  price('Final price'),
  finance('Finance'),
  won('Order won');

  const LeadStep(this.label);
  final String label;
}

/// The one thing a lead needs from the person holding the phone.
enum LeadNeed { bookVisit, redoVisit, askQuotation, shareQuotation, logVisit, nothing }

class Lead {
  Lead({
    required this.customer,
    required this.contact,
    required this.place,
    required this.machine,
    required this.value,
    required this.lakh,
    required this.step,
    required this.need,
    required this.next,
    this.visitTime,
  });

  final String customer, contact, place, machine, value;

  /// The same value in lakh, for adding up.
  final int lakh;
  final LeadStep step;
  LeadNeed need;

  /// What happens next, in one plain sentence.
  String next;
  String? visitTime;
}

enum TaskGroup {
  late('Late'),
  today('Today'),
  later('Later');

  const TaskGroup(this.label);
  final String label;
}

class TaskItem {
  TaskItem(this.title, this.from, this.due, this.group, [this.minutes]);
  final String title, from, due;
  final TaskGroup group;

  /// Minutes after midnight, when it has a time today.
  final int? minutes;
  bool done = false;
}

class WorkChoice {
  const WorkChoice(this.label, this.result);
  final String label, result;
}

/// Something waiting for a decision: a visit to check, a payment to confirm.
class WorkItem {
  WorkItem(this.page, this.kind, this.title, this.text, this.button, this.choices,
      {this.facts = const [], this.icon, this.late = false, this.photo = false, this.onDone});
  final AppPage page;
  final String kind, title, text, button;

  /// The first one is the usual answer.
  final List<WorkChoice> choices;
  final List<(String, String)> facts;

  /// Null shows the initials of [title].
  final IconData? icon;
  final bool late, photo;

  /// Runs with true for the usual answer.
  final ValueChanged<bool>? onDone;
  String? result;
}

/// One number on Home.
class Stat {
  const Stat(this.name, this.value, this.after, this.part, this.color, this.note,
      this.page, {this.warn = false});
  final String name, value, after, note;
  final double part;
  final Color color;
  final AppPage page;
  final bool warn;
}

class Fact {
  const Fact(this.name, this.value, this.text, {this.part, this.warn = false});
  final String name, value, text;
  final double? part;
  final bool warn;
}

class Facts {
  const Facts(this.title, this.rows, {this.icon});

  /// For things that are not people. Null shows initials.
  final IconData? icon;
  final String title;
  final List<Fact> rows;
}

/// Something with a day and a time in the Calendar.
class DayEvent {
  DayEvent(this.day, this.minutes, this.title, this.detail, {this.lead});
  final DateTime day;

  /// Minutes after midnight, so a day can be put in order.
  final int minutes;
  final String title, detail;
  final Lead? lead;
  bool done = false;

  String get time => clock(minutes ~/ 60, minutes % 60);
}

class SampleModel extends ChangeNotifier {
  static const leaveLeft = 8;

  /// Whose app this is. Changed with "View as".
  AppRole role = AppRole.salesManager;

  static final DateTime today = DateUtils.dateOnly(nowInIndia());
  static DateTime inDays(int days) =>
      DateTime(today.year, today.month, today.day + days);

  /// The open tab, counted along the role's own bar.
  int tab = 0;
  bool touring = false;

  /// Set once this person has asked for leave.
  final Map<AppRole, String> leaveAsked = {};
  bool guideCardHidden = false;
  final Set<String> guidesDone = {};

  /// Visits count once the GM and HR have approved them.
  int visitsCounted = 14;
  int visitsWaiting = 0;
  final int visitsTarget = 20;
  final int machinesSold = 3;
  final int machinesTarget = 5;

  final List<Lead> leads = [
    Lead(
      customer: 'Mahanadi Infra', contact: 'Suresh Patel',
      place: 'Siltara, Raipur', machine: '2 self-loading mixers',
      value: '₹74 lakh', lakh: 74, step: LeadStep.intro, need: LeadNeed.logVisit,
      next: 'Visit today at 11:00 am', visitTime: '11:00 am'),
    Lead(
      customer: 'Shivnath Minerals', contact: 'Anil Verma',
      place: 'Durg', machine: '1 drill rig',
      value: '₹1.85 Cr', lakh: 185, step: LeadStep.intro, need: LeadNeed.redoVisit,
      next: 'Sent back: the photo was not clear'),
    Lead(
      customer: 'Bastar Roadways', contact: 'Kavita Netam',
      place: 'Jagdalpur', machine: '1 excavator',
      value: '₹62 lakh', lakh: 62, step: LeadStep.price,
      need: LeadNeed.shareQuotation,
      next: 'Final quotation is ready to share'),
    Lead(
      customer: 'Kelo Constructions', contact: 'Imran Khan',
      place: 'Raigarh', machine: '3 self-loading mixers',
      value: '₹1.10 Cr', lakh: 110, step: LeadStep.intro, need: LeadNeed.bookVisit,
      next: 'Needs a visit booked'),
    Lead(
      customer: 'Arpa Aggregates', contact: 'Deepa Rao',
      place: 'Bilaspur', machine: '1 crusher plant',
      value: '₹2.40 Cr', lakh: 240, step: LeadStep.finance, need: LeadNeed.nothing,
      next: 'Waiting for Finance to confirm the payment'),
  ];

  List<TaskItem> get tasks => _tasks[role]!;
  List<DayEvent> get events => _events[role]!;

  final List<TaskItem> _visitTasks = [
    TaskItem('Send machine photos to Mahanadi Infra', 'From Meera, GM Sales',
        'Was due yesterday', TaskGroup.late),
    TaskItem('Collect GST papers from Bastar Roadways', 'From Finance',
        'Today, 4:00 pm', TaskGroup.today, 16 * 60),
    TaskItem('Update this month\'s visit plan', 'Added by you',
        'Today, 6:00 pm', TaskGroup.today, 18 * 60),
    TaskItem('Join the product training call', 'From HR',
        '${shortDate(inDays(2))}, 10:00 am', TaskGroup.later),
  ];

  late final List<DayEvent> _visitEvents = [
    DayEvent(today, 11 * 60, 'Visit Mahanadi Infra', 'Siltara, Raipur',
        lead: leads.first),
    DayEvent(today, 16 * 60 + 30, 'Sales team meeting', 'Raipur office'),
    DayEvent(inDays(1), 15 * 60, 'Call Deepa Rao', 'Arpa Aggregates'),
    DayEvent(inDays(2), 10 * 60, 'Product training call', 'Online, 45 minutes'),
  ];

  List<DayEvent> eventsOn(DateTime day) =>
      events.where((e) => DateUtils.isSameDay(e.day, day)).toList()
        ..sort((a, b) => a.minutes.compareTo(b.minutes));

  List<Lead> get needsYou => !role.visits ? const [] : leads
      .where((l) => l.need != LeadNeed.nothing && l.need != LeadNeed.logVisit)
      .toList();

  Lead? get nextVisit =>
      leads.where((l) => l.need == LeadNeed.logVisit).firstOrNull;

  int get openTasks => tasks.where((t) => !t.done).length;
  int get lateTasks => tasks.where((t) => t.group == TaskGroup.late && !t.done).length;

  void openTab(int index) {
    tab = index;
    notifyListeners();
  }

  void setTouring(bool on) {
    touring = on;
    if (on) tab = 0;
    notifyListeners();
  }

  void viewAs(AppRole r) {
    role = r;
    tab = 0;
    notifyListeners();
  }

  void askLeave(String kind, String from, String days) {
    final who = role;
    leaveAsked[who] = '$kind from $from, waiting for your manager';
    // The GM decides for the sales team. Others go to their own manager.
    if (who == AppRole.salesManager || who == AppRole.coordinator) {
      _work[AppRole.gmSales]!.add(WorkItem(
          AppPage.approvals, 'Leave', who.person, '$kind, $days from $from',
          'Open', _yesNo,
          facts: [('Role', who.label), ('Leave', kind), ('From', from), ('For', days)],
          onDone: (yes) => leaveAsked[who] = yes
              ? '$kind from $from, now with HR'
              : '$kind from $from was not approved'));
    }
    notifyListeners();
  }

  List<WorkItem> workOn(AppPage page) =>
      _work[role]!.where((w) => w.page == page).toList();
  List<WorkItem> get openWork =>
      _work[role]!.where((w) => w.result == null).toList();

  /// What fits on Home: a few of each kind of page, so none hides another.
  List<WorkItem> get topWork {
    final pages = {for (final w in openWork) w.page};
    return [
      for (final p in pages)
        ...openWork.where((w) => w.page == p).take(pages.length > 1 ? 2 : 4),
    ];
  }

  void settle(WorkItem item, WorkChoice choice) {
    item.result = choice.result;
    item.onDone?.call(choice == item.choices.first);
    notifyListeners();
  }

  void toggleTask(TaskItem t) {
    t.done = !t.done;
    notifyListeners();
  }

  void bookVisit(Lead l, DateTime day, int minutes) {
    final event =
        DayEvent(day, minutes, 'Visit ${l.customer}', l.place, lead: l);
    events.add(event);
    l
      ..need = LeadNeed.nothing
      ..visitTime = event.time
      ..next = 'Visit booked for ${shortDate(day)} at ${event.time}';
    notifyListeners();
  }

  void visitLogged(Lead l,
      {required bool wantsQuotation, required List<(String, String)> report}) {
    visitsWaiting++;
    for (final e in events.where((e) => e.lead == l)) {
      e.done = true;
    }
    l
      ..need = wantsQuotation ? LeadNeed.askQuotation : LeadNeed.nothing
      ..next = wantsQuotation
          ? 'Visit sent. Now ask for the quotation'
          : 'Visit sent, waiting for the GM to check';
    _work[AppRole.gmSales]!.insert(0, WorkItem(
        AppPage.approvals, 'Visits', l.customer, 'Visited by Rajat Sharma today',
        'Check', _checkVisit,
        photo: true, facts: report,
        onDone: (yes) {
          if (yes) {
            if (l.need == LeadNeed.nothing) l.next = 'Visit verified, now with HR';
            _work[AppRole.hr]!.insert(0, WorkItem(
                AppPage.approvals, 'Visits', l.customer,
                'Rajat Sharma, verified by the GM', 'Check', _yesNo,
                photo: true, facts: report,
                onDone: (ok) {
                  if (ok) {
                    visitsWaiting--;
                    visitsCounted++;
                  }
                }));
          } else {
            visitsWaiting--;
            l
              ..need = LeadNeed.redoVisit
              ..next = 'Sent back: please do this visit again';
          }
        }));
    notifyListeners();
  }

  /// The Sales Manager asks; it lands on the Coordinator's desk.
  void quotationAsked(Lead l, String price) {
    l
      ..need = LeadNeed.nothing
      ..next = 'Quotation is being prepared';
    _work[AppRole.coordinator]!.insert(0, WorkItem(
        AppPage.quotations, 'To prepare', l.customer,
        '${l.machine}, asked today', 'Prepare', _prepare,
        facts: [
          ('Asked by', 'Rajat Sharma'),
          ('Machine', l.machine),
          ('Price', price),
          ('Deliver to', l.place),
        ],
        onDone: (yes) => l
          ..need = yes ? LeadNeed.shareQuotation : LeadNeed.askQuotation
          ..next = yes
              ? 'Quotation is ready to share'
              : 'The desk needs more details'));
    notifyListeners();
  }

  void quotationShared(Lead l) {
    l
      ..need = LeadNeed.nothing
      ..next = 'Quotation shared. Call in 2 days to follow up';
    notifyListeners();
  }

  void finishGuide(String id) {
    guidesDone.add(id);
    notifyListeners();
  }

  void hideGuideCard() {
    guideCardHidden = true;
    notifyListeners();
  }

  // ---- What the other roles see ----

  static const _yesNo = [
    WorkChoice('Approve', 'Approved'),
    WorkChoice('Do not approve', 'Not approved'),
  ];
  static const _checkVisit = [
    WorkChoice('Yes, verify this visit', 'Verified, now with HR'),
    WorkChoice('Send it back', 'Sent back'),
  ];
  static const _prepare = [
    WorkChoice('Quotation is ready', 'Ready to share'),
    WorkChoice('Ask for more details', 'Sent back for details'),
  ];
  static const _confirm = [
    WorkChoice('Yes, ready to sign', 'Confirmed'),
    WorkChoice('Send it back', 'Sent back'),
  ];
  static const _arrived = [
    WorkChoice('The money has arrived', 'Payment recorded'),
    WorkChoice('Not yet, remind me', 'Reminder set for tomorrow'),
  ];
  static const _mark = [
    WorkChoice('Present', 'Present'),
    WorkChoice('Half day', 'Half day'),
    WorkChoice('On leave', 'On leave'),
    WorkChoice('Absent', 'Absent'),
  ];

  late final Map<AppRole, List<WorkItem>> _work = {
    AppRole.salesManager: [
      WorkItem(AppPage.approvals, 'Leave', 'Sunil Dewangan',
          'Casual leave, 1 day', 'Open', _yesNo,
          facts: [('Role', 'Sales team'), ('From', shortDate(inDays(3))), ('For', '1 day')]),
    ],
    AppRole.coordinator: [
      WorkItem(AppPage.quotations, 'To prepare', 'Hasdeo Earthmovers',
          '1 excavator, asked yesterday', 'Prepare', _prepare, late: true,
          facts: [('Asked by', 'Rajat Sharma'), ('Machine', '1 excavator'),
            ('Price', '₹58 lakh'), ('Deliver to', 'Korba')]),
      WorkItem(AppPage.quotations, 'To prepare', 'Indravati Builders',
          '2 self-loading mixers, asked today', 'Prepare', _prepare,
          facts: [('Asked by', 'Farah Ali'), ('Machine', '2 self-loading mixers'),
            ('Price', '₹72 lakh'), ('Deliver to', 'Kondagaon')]),
      WorkItem(AppPage.quotations, 'To prepare', 'Maikal Stone Works',
          '1 crusher plant, asked today', 'Prepare', _prepare,
          facts: [('Asked by', 'Farah Ali'), ('Machine', '1 crusher plant'),
            ('Price', '₹2.10 Cr'), ('Deliver to', 'Kawardha')]),
    ],
    AppRole.gmSales: [
      WorkItem(AppPage.approvals, 'Visits', 'Hasdeo Earthmovers',
          'Visited by Farah Ali yesterday', 'Check', _checkVisit, photo: true,
          facts: [('Met', 'Rakesh Sinha'), ('Place', 'Korba'),
            ('Machine', '1 excavator'), ('Interest', 'Hot')]),
      WorkItem(AppPage.approvals, 'Visits', 'Indravati Builders',
          'Visited by Sunil Dewangan yesterday', 'Check', _checkVisit, photo: true,
          facts: [('Met', 'Lata Markam'), ('Place', 'Kondagaon'),
            ('Machine', '2 self-loading mixers'), ('Interest', 'Warm')]),
      WorkItem(AppPage.approvals, 'New leads', 'Maikal Stone Works',
          '1 crusher plant, added by Farah Ali', 'Open', _yesNo,
          facts: [('Contact', 'Harish Tiwari'), ('Place', 'Kawardha'),
            ('Machine', '1 crusher plant'), ('Value', '₹2.10 Cr')]),
      WorkItem(AppPage.approvals, 'Leave', 'Farah Ali',
          'Sick leave, 2 days', 'Open', _yesNo,
          facts: [('Role', 'Sales Manager'), ('From', shortDate(inDays(1))),
            ('For', '2 days'), ('Leave left', '6 days')]),
    ],
    AppRole.finance: [
      WorkItem(AppPage.payments, 'Overdue', 'Kanker Infra',
          '₹12 lakh, 4 days late', 'Open', _arrived, late: true,
          facts: [('Still due', '₹12 lakh'), ('Promised', shortDate(inDays(-4))),
            ('Dealership', 'Bhilai'), ('Sales Manager', 'Sunil Dewangan')]),
      WorkItem(AppPage.payments, 'Deals to confirm', 'Arpa Aggregates',
          '₹2.40 Cr, Raipur', 'Check', _confirm,
          facts: [('Machine', '1 crusher plant'), ('Agreed price', '₹2.40 Cr'),
            ('Paying by', 'Bank loan'), ('Bank order', 'Verified by the GM')]),
      WorkItem(AppPage.payments, 'Deals to confirm', 'Tandula Mines',
          '₹1.32 Cr, Durg', 'Check', _confirm,
          facts: [('Machine', '1 drill rig'), ('Agreed price', '₹1.32 Cr'),
            ('Paying by', 'Advance'), ('Advance', '₹20 lakh')]),
      WorkItem(AppPage.payments, 'Due this week', 'Shabari Roads',
          '₹35 lakh, due ${shortDate(inDays(2))}', 'Open', _arrived,
          facts: [('Still due', '₹35 lakh'), ('Promised', shortDate(inDays(2))),
            ('Dealership', 'Jagdalpur')]),
    ],
    AppRole.hr: [
      for (final (name, text) in [
        ('Farah Ali', 'Sales Manager, Bilaspur'),
        ('Sunil Dewangan', 'Sales team, Bhilai'),
        ('Deepak Nishad', 'Service engineer, Raipur'),
        ('Geeta Nag', 'Finance Executive'),
      ])
        WorkItem(AppPage.attendance, 'Still to mark', name, text, 'Mark', _mark,
            facts: [('Day', longDate(today))]),
      WorkItem(AppPage.approvals, 'Leave', 'Rohit Verma',
          'Casual leave, manager said yes', 'Open', _yesNo,
          facts: [('Role', 'Finance Executive'), ('From', shortDate(inDays(4))),
            ('For', '1 day'), ('Leave left', '5 days')]),
      WorkItem(AppPage.approvals, 'Joining papers', 'Anjali Rathore',
          '4 papers to check', 'Check', _yesNo,
          facts: [('Photo', 'Added'), ('Marksheet', 'Added'),
            ('Aadhaar', 'Added'), ('PAN', 'Added')]),
    ],
    AppRole.ceo: [
      WorkItem(AppPage.approvals, 'Leave', 'Meera Iyer',
          'Earned leave, 3 days', 'Open', _yesNo,
          facts: [('Role', 'GM - Sales'), ('From', shortDate(inDays(5))),
            ('For', '3 days'), ('Leave left', '11 days')]),
      WorkItem(AppPage.approvals, 'Leave', 'Neha Gupta',
          'Casual leave, 1 day', 'Open', _yesNo,
          facts: [('Role', 'HR & Admin Manager'), ('From', shortDate(inDays(2))),
            ('For', '1 day'), ('Leave left', '7 days')]),
    ],
  };

  late final Map<AppRole, List<TaskItem>> _tasks = {
    AppRole.salesManager: _visitTasks,
    AppRole.coordinator: [
      TaskItem('Load the new tender sheet', 'From Meera, GM Sales',
          'Today, 1:00 pm', TaskGroup.today, 13 * 60),
      TaskItem('Correct 3 customer phone numbers', 'Added by you', 'Today, 5:00 pm',
          TaskGroup.today, 17 * 60),
    ],
    AppRole.gmSales: [
      TaskItem('Set next month\'s targets', 'Added by you', 'Today, 5:00 pm',
          TaskGroup.today, 17 * 60),
      TaskItem('Review mixer prices', 'From the CEO',
          shortDate(inDays(2)), TaskGroup.later),
    ],
    AppRole.finance: [
      TaskItem('Send the invoice to Shabari Roads', 'From Meera, GM Sales',
          'Was due yesterday', TaskGroup.late),
      TaskItem('Match the bank statement', 'Added by you', 'Today, 3:00 pm',
          TaskGroup.today, 15 * 60),
    ],
    AppRole.hr: [
      TaskItem('Call Anjali about joining day', 'Added by you', 'Today, 12:30 pm',
          TaskGroup.today, 12 * 60 + 30),
      TaskItem('Share the holiday list', 'From the CEO',
          shortDate(inDays(3)), TaskGroup.later),
    ],
    AppRole.ceo: [
      TaskItem('Read the monthly sales note', 'From Meera, GM Sales',
          'Today, 6:00 pm', TaskGroup.today, 18 * 60),
    ],
  };

  late final Map<AppRole, List<DayEvent>> _events = {
    AppRole.salesManager: _visitEvents,
    AppRole.coordinator: [
      DayEvent(today, 16 * 60 + 30, 'Sales team meeting', 'Raipur office'),
    ],
    AppRole.gmSales: [
      DayEvent(today, 11 * 60 + 30, 'Call with the bank', 'Arpa Aggregates loan'),
      DayEvent(today, 16 * 60 + 30, 'Sales team meeting', 'Raipur office'),
      DayEvent(inDays(1), 10 * 60, 'Monthly review', 'With the CEO'),
    ],
    AppRole.finance: [
      DayEvent(today, 11 * 60, 'Bank visit', 'Raipur main branch'),
      DayEvent(inDays(2), 15 * 60, 'Payment review', 'With the GM'),
    ],
    AppRole.hr: [
      DayEvent(today, 15 * 60, 'Interview', 'Service engineer, Bhilai'),
    ],
    AppRole.ceo: [
      DayEvent(today, 12 * 60, 'Dealership review', 'Raipur and Bilaspur'),
      DayEvent(inDays(1), 10 * 60, 'Monthly review', 'With the GM'),
    ],
  };

  int _waiting(AppPage page) =>
      workOn(page).where((w) => w.result == null).length;

  /// The three numbers on Home.
  List<Stat> get stats {
    const blue = AppColors.blue, green = AppColors.green, amber = AppColors.amber;
    final finished = tasks.length - openTasks;
    final work = Stat('Tasks', '$finished', ' / ${tasks.length}',
        finished / tasks.length, amber, lateTasks > 0 ? '$lateTasks late' : 'done',
        AppPage.tasks, warn: lateTasks > 0);
    Stat left(String name, AppPage page, String note) {
      final all = workOn(page).length, open = _waiting(page);
      return Stat(name, '$open', ' waiting', all == 0 ? 1 : (all - open) / all, blue,
          open == 0 ? 'all clear' : note, page);
    }
    return switch (role) {
      AppRole.salesManager => [
          Stat('Visits', '$visitsCounted', ' / $visitsTarget',
              visitsCounted / visitsTarget, blue,
              visitsWaiting == 0 ? 'this month' : '$visitsWaiting waiting',
              AppPage.sales),
          Stat('Sold', '$machinesSold', ' / $machinesTarget',
              machinesSold / machinesTarget, green, 'this month', AppPage.sales),
          work,
        ],
      AppRole.coordinator => [
          left('Quotations', AppPage.quotations, '1 late'),
          const Stat('Shared', '18', '', .72, green, 'this month', AppPage.quotations),
          work,
        ],
      AppRole.gmSales => [
          left('Approvals', AppPage.approvals, 'for you'),
          const Stat('Sold', '11', ' / 18', 11 / 18, green, 'team, this month',
              AppPage.sales),
          const Stat('Visits', '52', ' / 80', 52 / 80, amber, 'team, this month',
              AppPage.sales),
        ],
      AppRole.finance => [
          left('Payments', AppPage.payments, '1 overdue'),
          const Stat('Received', '₹4.6', ' Cr', .7, green, 'this month',
              AppPage.payments),
          work,
        ],
      AppRole.hr => [
          Stat('Marked', '${42 + 4 - _waiting(AppPage.attendance)}', ' / 46',
              (46 - _waiting(AppPage.attendance)) / 46, green, 'today',
              AppPage.attendance),
          left('Approvals', AppPage.approvals, 'for you'),
          work,
        ],
      AppRole.ceo => [
          const Stat('Sales', '₹9.2', ' Cr', 9.2 / 14, green, 'goal ₹14 Cr',
              AppPage.analytics),
          const Stat('Sold', '16', ' / 25', 16 / 25, blue, 'machines',
              AppPage.analytics),
          left('Approvals', AppPage.approvals, 'for you'),
        ],
    };
  }

  /// Lists to read under the work.
  List<Facts> get facts => switch (role) {
        AppRole.salesManager => const [],
        AppRole.coordinator => const [
            Facts('New tenders', [
              Fact('Road widening, Dhamtari', '₹42 Cr', 'Public Works, not given to anyone'),
              Fact('Canal lining, Mahasamund', '₹18 Cr', 'Water Resources, not given to anyone'),
            ], icon: Icons.public_rounded),
          ],
        AppRole.gmSales => const [
            Facts('Your team this month', [
              Fact('Rajat Sharma', '14 / 20', 'visits, 3 machines sold', part: .7),
              Fact('Farah Ali', '17 / 20', 'visits, 5 machines sold', part: .85),
              Fact('Sunil Dewangan', '8 / 20', 'visits, 1 machine sold', part: .4, warn: true),
            ]),
          ],
        AppRole.finance => const [
            Facts('Still to come, by dealership', [
              Fact('Bhilai', '₹12 lakh', '1 payment is late', warn: true),
              Fact('Jagdalpur', '₹35 lakh', '1 payment this week'),
            ], icon: Icons.storefront_rounded),
          ],
        AppRole.hr => const [
            Facts('Away today', [
              Fact('Rohit Verma', 'Leave', 'Casual leave, back tomorrow'),
              Fact('Kiran Yadav', 'Leave', 'Sick leave, back on Friday'),
            ]),
          ],
        AppRole.ceo => const [
            Facts('Sales by dealership', [
              Fact('Raipur', '₹4.1 Cr', '7 machines', part: .82),
              Fact('Bilaspur', '₹3.0 Cr', '5 machines', part: .6),
              Fact('Bhilai', '₹2.1 Cr', '4 machines', part: .42),
            ], icon: Icons.storefront_rounded),
            Facts('Late work', [
              Fact('Rajat Sharma', '1 late', 'Send machine photos', warn: true),
              Fact('Vikram Jain', '1 late', 'Send the invoice to Shabari Roads', warn: true),
            ]),
          ],
      };
}

class SampleScope extends InheritedNotifier<SampleModel> {
  const SampleScope({super.key, required SampleModel model, required super.child})
      : super(notifier: model);

  static SampleModel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SampleScope>()!.notifier!;
}
