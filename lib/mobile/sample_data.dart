import 'package:flutter/material.dart';

import 'dates.dart';
import 'jobs.dart';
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
      {this.facts = const [], this.icon, this.late = false, this.job, this.onDone});
  final AppPage page;
  final String kind, title, text, button;

  /// The first one is the usual answer.
  final List<WorkChoice> choices;
  final List<(String, String)> facts;

  /// Null shows the initials of [title].
  final IconData? icon;
  final bool late;

  /// What its own page works on. Null means a yes or no is enough.
  final Object? job;

  /// Runs with true for the usual answer, else with the reason.
  final void Function(bool yes, String reason)? onDone;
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
          onDone: (yes, _) => leaveAsked[who] = yes
              ? '$kind from $from, now with HR'
              : '$kind from $from was not approved'));
    }
    notifyListeners();
  }

  List<WorkItem> workOn(AppPage page) =>
      _work[role]!.where((w) => w.page == page).toList();
  List<WorkItem> get openWork => [
        if (role == AppRole.hr && waitingOn(AppPage.attendance) > 0)
          WorkItem(AppPage.attendance, '', 'Mark attendance',
              '${waitingOn(AppPage.attendance)} people are not marked yet', 'Mark', const [],
              icon: Icons.how_to_reg_rounded, job: const GoTo(AppPage.attendance)),
        ..._work[role]!.where((w) => w.result == null),
      ];

  /// The number on a menu button.
  int waitingOn(AppPage page) => page == AppPage.attendance
      ? isDayOff(today)
          ? 0
          : staff.where((s) => markOn(0, s.name) == null).length
      : workOn(page).where((w) => w.result == null).length;

  /// What fits on Home: a few of each kind of page, so none hides another.
  List<WorkItem> get topWork {
    final pages = {for (final w in openWork) w.page};
    return [
      for (final p in pages)
        ...openWork.where((w) => w.page == p).take(pages.length > 1 ? 2 : 4),
    ];
  }

  void decide(WorkItem item, bool yes, String result, [String reason = '']) {
    item.result = result;
    item.onDone?.call(yes, reason);
    notifyListeners();
  }

  // ---- Attendance ----

  static bool isDayOff(DateTime day) => day.weekday == DateTime.sunday;

  /// What HR saved, by how many days ago. Earlier days are already done.
  final Map<int, Map<String, DayMark>> _marks = {0: {...markedEarly}};

  DayMark? markOn(int daysAgo, String person) {
    final saved = _marks[daysAgo]?[person];
    return saved ?? (daysAgo == 0 ? null : DayMark.present);
  }

  void saveMarks(int daysAgo, Map<String, DayMark> marks) {
    (_marks[daysAgo] ??= {}).addAll(marks);
    notifyListeners();
  }

  // ---- Quotations ----

  final List<Quote> quotes = [
    Quote(customer: 'Hasdeo Earthmovers', askedBy: 'Rajat Sharma', asked: 'yesterday',
        site: 'Korba', late: true, pan: '',
        note: 'They want delivery before the 20th.',
        lines: [QuoteLine('Excavator', 1, 5800000)]),
    Quote(customer: 'Indravati Builders', askedBy: 'Farah Ali', asked: 'today',
        site: 'Kondagaon', lines: [QuoteLine('Self-loading mixer', 2, 3600000)]),
    Quote(customer: 'Maikal Stone Works', askedBy: 'Farah Ali', asked: 'today',
        site: 'Kawardha', lines: [QuoteLine('Crusher plant', 1, 21000000)]),
    Quote(customer: 'Bastar Roadways', askedBy: 'Rajat Sharma', asked: 'yesterday',
        site: 'Jagdalpur', status: QuoteStatus.ready,
        lines: [QuoteLine('Excavator', 1, 6200000)]),
    Quote(customer: 'Tandula Mines', askedBy: 'Farah Ali', asked: 'last week',
        site: 'Balod', status: QuoteStatus.shared,
        lines: [QuoteLine('Drill rig', 1, 13200000)]),
  ];

  Quote? quoteOf(Lead l) => quotes.where((q) => q.customer == l.customer).firstOrNull;

  WorkItem _quoteItem(Quote q) => WorkItem(AppPage.quotations, 'To prepare', q.customer,
      '${q.machines}, asked ${q.asked}', 'Prepare', const [], late: q.late, job: q);
  WorkItem itemFor(Quote q) =>
      _work[AppRole.coordinator]!.firstWhere((w) => w.job == q);

  void quotationReady(WorkItem item, Quote q) {
    q.status = QuoteStatus.ready;
    leads.where((l) => l.customer == q.customer).firstOrNull
      ?..need = LeadNeed.shareQuotation
      ..next = 'Quotation is ready to share';
    decide(item, true, 'Ready to share');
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
    String fact(String name) => report.firstWhere((f) => f.$1 == name).$2;
    final proof = VisitProof(
        by: AppRole.salesManager.person, stamp: '${fact('Place')}, ${fact('Time')}');
    void redo(String reason) => l
      ..need = LeadNeed.redoVisit
      ..next = 'Sent back: ${reason.toLowerCase()}';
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
        'Check', const [], facts: report, job: proof,
        onDone: (yes, reason) {
          if (yes) {
            if (l.need == LeadNeed.nothing) l.next = 'Visit verified, now with HR';
            _work[AppRole.hr]!.insert(0, WorkItem(
                AppPage.approvals, 'Visits', l.customer,
                'Rajat Sharma, verified by the GM', 'Check', const [],
                facts: report, job: proof,
                onDone: (ok, reason) {
                  visitsWaiting--;
                  if (ok) {
                    visitsCounted++;
                  } else {
                    redo(reason);
                  }
                }));
          } else {
            visitsWaiting--;
            redo(reason);
          }
        }));
    notifyListeners();
  }

  /// The Sales Manager asks; it lands on the Coordinator's desk.
  void quotationAsked(Lead l, Quote q) {
    l
      ..need = LeadNeed.nothing
      ..next = 'Quotation is being prepared';
    quotes
      ..removeWhere((old) => old.customer == q.customer)
      ..insert(0, q);
    _work[AppRole.coordinator]!
      ..removeWhere((w) => w.title == q.customer)
      ..insert(0, _quoteItem(q));
    notifyListeners();
  }

  void quotationShared(Lead l) {
    quoteOf(l)?.status = QuoteStatus.shared;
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

  // ---- Deals with Finance ----

  final List<Deal> deals = [
    Deal(customer: 'Kanker Infra', machine: '1 excavator', dealership: 'Bhilai',
        by: 'Sunil Dewangan', price: 6200000, received: 5000000, expected: 1200000,
        step: DealStep.due, dueText: 'Late. They promised it for ${shortDate(inDays(-4))}'),
    Deal(customer: 'Arpa Aggregates', machine: '1 crusher plant', dealership: 'Raipur',
        by: 'Rajat Sharma', price: 24000000, expected: 24000000, step: DealStep.bank),
    Deal(customer: 'Tandula Mines', machine: '1 drill rig', dealership: 'Bhilai',
        by: 'Farah Ali', price: 13200000, expected: 2000000, step: DealStep.advance),
    Deal(customer: 'Sendri Cement', machine: '1 self-loading mixer',
        dealership: 'Bilaspur', by: 'Farah Ali', price: 3700000, step: DealStep.sign),
    Deal(customer: 'Shabari Roads', machine: '1 excavator', dealership: 'Raipur',
        by: 'Rajat Sharma', price: 6000000, received: 2500000, expected: 3500000,
        step: DealStep.due, dueText: 'They promised it for ${shortDate(inDays(2))}'),
  ];

  WorkItem _dealItem(int i, Deal d) => WorkItem(
      AppPage.payments, '', d.customer,
      switch (d.step) {
        DealStep.advance => 'Confirm the ${shortRupees(d.expected)} advance',
        DealStep.bank => '${shortRupees(d.left)}, paid by the bank',
        DealStep.sign => 'Check it is ready to sign',
        DealStep.due when i == 0 => '${shortRupees(d.left)}, 4 days late',
        DealStep.due => '${shortRupees(d.left)}, due ${shortDate(inDays(2))}',
      },
      d.step == DealStep.due ? 'Record' : 'Check', const [],
      late: i == 0, job: d,
      onDone: (yes, _) {
        if (yes) {
          leads.where((l) => l.customer == d.customer).firstOrNull?.next =
              'Finance has recorded the payment';
        }
      });

  // ---- What the other roles see ----

  static const _yesNo = [
    WorkChoice('Approve', 'Approved'),
    WorkChoice('Do not approve', 'Not approved'),
  ];
  late final Map<AppRole, List<WorkItem>> _work = {
    AppRole.salesManager: [
      WorkItem(AppPage.approvals, 'Leave', 'Sunil Dewangan',
          'Casual leave, 1 day', 'Open', _yesNo,
          facts: [('Role', 'Sales team'), ('From', shortDate(inDays(3))), ('For', '1 day')]),
    ],
    AppRole.coordinator: [
      for (final q in quotes)
        if (q.status == QuoteStatus.asked) _quoteItem(q),
    ],
    AppRole.gmSales: [
      WorkItem(AppPage.approvals, 'Visits', 'Hasdeo Earthmovers',
          'Visited by Farah Ali yesterday', 'Check', const [],
          job: const VisitProof(by: 'Farah Ali', stamp: 'Korba, yesterday 3:40 pm',
              remark: 'Will decide after seeing the price.'),
          facts: [('Met', 'Rakesh Sinha'), ('Place', 'Korba'),
            ('Machine', '1 excavator'), ('Interest', 'Hot')]),
      WorkItem(AppPage.approvals, 'Visits', 'Indravati Builders',
          'Visited by Sunil Dewangan yesterday', 'Check', const [],
          job: const VisitProof(by: 'Sunil Dewangan', stamp: 'Keshkal, yesterday 5:15 pm',
              flag: 'This was logged 32 km away from the customer. Look closely.'),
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
      for (final (i, d) in deals.indexed) _dealItem(i, d),
    ],
    AppRole.hr: [
      WorkItem(AppPage.approvals, 'Leave', 'Rohit Verma',
          'Casual leave, manager said yes', 'Open', _yesNo,
          facts: [('Role', 'Finance Executive'), ('From', shortDate(inDays(4))),
            ('For', '1 day'), ('Leave left', '5 days')]),
      WorkItem(AppPage.approvals, 'Joining papers', 'Anjali Rathore',
          '4 papers to check', 'Check', const [],
          job: const JoiningPapers('Anjali Rathore', 'Service engineer, joins on Monday',
              ['Photo', 'Marksheet', 'Aadhaar', 'PAN'])),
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

  /// The three numbers on Home.
  List<Stat> get stats {
    const blue = AppColors.blue, green = AppColors.green, amber = AppColors.amber;
    final finished = tasks.length - openTasks;
    final work = Stat('Tasks', '$finished', ' / ${tasks.length}',
        finished / tasks.length, amber, lateTasks > 0 ? '$lateTasks late' : 'done',
        AppPage.tasks, warn: lateTasks > 0);
    Stat left(String name, AppPage page) {
      final all = workOn(page).length, open = waitingOn(page);
      final late = openWork.where((w) => w.page == page && w.late).length;
      return Stat(name, '$open', ' waiting', all == 0 ? 1 : (all - open) / all, blue,
          open == 0 ? 'all clear' : late > 0 ? '$late late' : 'for you', page,
          warn: late > 0);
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
          left('Quotations', AppPage.quotations),
          Stat('Shared', '${17 + quotes.where((q) => q.status == QuoteStatus.shared).length}',
              '', .72, green, 'this month', AppPage.quotations),
          work,
        ],
      AppRole.gmSales => [
          left('Approvals', AppPage.approvals),
          const Stat('Sold', '11', ' / 18', 11 / 18, green, 'team, this month',
              AppPage.sales),
          const Stat('Visits', '52', ' / 80', 52 / 80, amber, 'team, this month',
              AppPage.sales),
        ],
      AppRole.finance => [
          left('Payments', AppPage.payments),
          const Stat('Received', '₹4.6', ' Cr', .7, green, 'this month',
              AppPage.payments),
          work,
        ],
      AppRole.hr => [
          Stat('Marked', '${staff.length - waitingOn(AppPage.attendance)}',
              ' / ${staff.length}',
              1 - waitingOn(AppPage.attendance) / staff.length, green, 'today',
              AppPage.attendance),
          left('Approvals', AppPage.approvals),
          work,
        ],
      AppRole.ceo => [
          const Stat('Sales', '₹9.2', ' Cr', 9.2 / 14, green, 'goal ₹14 Cr',
              AppPage.analytics),
          const Stat('Sold', '16', ' / 25', 16 / 25, blue, 'machines',
              AppPage.analytics),
          left('Approvals', AppPage.approvals),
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
        AppRole.finance => [
            Facts('Still to come, by dealership', [
              for (final place in {for (final d in deals) d.dealership})
                Fact(place,
                    shortRupees(deals
                        .where((d) => d.dealership == place)
                        .fold(0, (sum, d) => sum + d.left)),
                    '${deals.where((d) => d.dealership == place && d.left > 0).length} deals'),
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
