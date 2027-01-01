import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'accounts.dart';
import 'dates.dart';
import 'jobs.dart';
import 'kit.dart' show Choice;
import 'roles.dart';
import 'sample_store.dart';
import 'store.dart';
import 'task_words.dart';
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
enum LeadNeed {
  bookVisit, redoVisit, askQuotation, shareQuotation, logVisit, finalPrice, handOver,
  bankOrder, nothing
}

/// Shown where a lead has no name to ask for.
const noContact = 'No contact yet';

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
    this.phone,
  });

  /// What the server calls it.
  String get id => customer;

  /// Null when nobody has written it down.
  final String? phone;

  /// Where the site is, for the map.
  String get mapPlace => place;

  /// What the server calls the visit that is booked.
  String? get bookedVisit => id;

  /// Finance still waits for part of the money.
  bool get owes => false;

  /// Who works on it. Null in the samples.
  String? get owner => null;
  String? get ownerId => null;
  final String customer, contact, place, machine, value;

  /// What they asked for, in their own words.
  String about = '';

  /// Closed without an order. [next] says why.
  bool lost = false;

  /// Who added it. The samples have one Sales Manager.
  String addedBy = AppRole.salesManager.person;

  /// How it came to us, by the names the lead list filters on.
  Set<String> cameFrom = const {'Added by the team'};
  static const waysIn = [
    'From the CEO', 'From a tender', 'Added by the team', 'Not given out yet',
  ];

  /// The same value in lakh, for adding up.
  final int lakh;
  LeadStep step;
  LeadNeed need;

  /// What a new quotation starts with.
  List<QuoteLine> get wants {
    final count = int.parse(machine.split(' ').first);
    final model = machinePrices.keys
        .firstWhere((m) => machine.toLowerCase().contains(m.toLowerCase()));
    return [QuoteLine(model, count, lakh * 100000 ~/ count)];
  }

  /// Null uses the made-up number.
  String? get gstin => null;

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
  TaskItem(String written, this.from, this.due, this.group, [this.minutes, String? id])
      : id = id ?? written,
        title = TaskWords.read(written).title,
        priority = TaskWords.read(written).priority;
  final String title, priority, from, due;

  /// Whom it is for. Empty when nobody is named.
  String customer = '';
  final TaskGroup group;

  /// Minutes after midnight, when it has a time today.
  final int? minutes;
  bool done = false;

  /// What the server calls it, and how it stands there.
  final String id;
  String get status => done ? 'closed' : 'assigned';
}

class WorkChoice {
  const WorkChoice(this.label, this.result);
  final String label, result;
}

/// Something waiting for a decision: a visit to check, a payment to confirm.
class WorkItem {
  WorkItem(this.page, this.kind, this.title, this.text, this.button, this.choices,
      {this.facts = const [], this.icon, this.late = false, this.job, this.onDone,
      this.send, this.whyNot = const [], this.paper});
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

  /// Saves it on the server. Only used with a server.
  final Future<void> Function(bool yes, String reason)? send;

  /// When not empty, a no needs one of these reasons.
  final List<String> whyNot;

  /// Opens the PDF this is about. Gives back what went wrong, or null.
  final Future<String?> Function()? paper;
  String? result;
}

/// The photo of a visit and where it was taken. No bytes shows the drawing.
class VisitPhoto {
  const VisitPhoto({this.bytes, this.latitude = 0, this.longitude = 0, this.accuracy = 0});
  final Uint8List? bytes;
  final double latitude, longitude, accuracy;
}

/// Made-up company data on the real server, for the people who test.
class TestRoom {
  const TestRoom({required this.maySwitch, required this.actingFor, this.version = ''});

  /// The version of the company's system that is being tested.
  final String version;

  /// Some testers may look through anybody's eyes, others only their own.
  final bool maySwitch;

  /// Who is really signed in, while they look through somebody else's eyes.
  final String? actingFor;
}

class VisitReport {
  const VisitReport({required this.photo, required this.met, required this.result,
      required this.interest, required this.machines, required this.note, this.nextVisit,
      this.phone = '', this.site = '', this.wishes = const {}});
  final VisitPhoto photo;
  final String met, result, interest, note;
  final Set<String> machines;
  final DateTime? nextVisit;

  /// The number of the person they met, and the name of the site.
  final String phone, site;

  /// How many of each machine, and what they would pay for one.
  final Map<String, (int, int?)> wishes;
}

class PdfFile {
  const PdfFile(this.name, [this.bytes]);
  final String name;
  final Uint8List? bytes;
}

/// A point on the map, with what is known about it.
class SitePlace {
  const SitePlace(this.name, this.latitude, this.longitude,
      {this.town = '', this.district = '', this.pin = '', this.street = '', this.area = ''});
  final String name, town, district, pin, street, area;
  final double latitude, longitude;
}

/// A photo or PDF of somebody's own paper.
class PaperFile {
  const PaperFile(this.name, this.type, this.bytes);
  final String name, type;
  final Uint8List bytes;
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
  DayEvent(this.day, this.minutes, this.title, this.detail, {this.lead, this.meeting});
  final DateTime day;

  /// Minutes after midnight, so a day can be put in order. -1 is any time.
  final int minutes;
  final String title, detail;
  Lead? lead;

  /// The server's meeting, when somebody can change or call it off.
  final Map<String, dynamic>? meeting;
  bool done = false;

  /// What the server calls a booked visit.
  String? visit;

  /// What became of a visit that was made.
  String outcome = 'Sent to your GM';

  /// What the visit is for, as it was written when it was booked.
  String note = '';

  /// The report of a visit that nobody has checked yet: it can be corrected.
  Map<String, dynamic>? report;

  String get time => minutes < 0 ? 'any time' : clock(minutes ~/ 60, minutes % 60);
}

/// Everything the pages read and do, with made-up data. `LiveModel` does the
/// same with a server. What people do returns null when it is saved, else what
/// to tell them.
class SampleModel extends ChangeNotifier {
  bool get isLive => false;

  /// Where the newer pages read and write.
  late final Store store = SampleStore(this);

  /// Goes up when something was saved, so open pages load again.
  int saves = 0;

  /// Runs [work] and says null when it is saved, else what to tell the person.
  Future<String?> send(Future<void> Function(Store) work) async {
    try {
      await work(store);
    } on ApiProblem catch (e) {
      return e.text;
    }
    saves++;
    notifyListeners();
    return null;
  }

  /// What a tapped phone message is about, until it is opened.
  Json? fromMessage;
  void openFromMessage(Json about) {
    fromMessage = about;
    notifyListeners();
  }

  /// The server's names for what a role may do.
  bool may(String what) => _mayDo[what]?.contains(role) ?? false;
  static const _sellers = {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales, AppRole.ceo};
  static const _runners = {AppRole.admin, AppRole.ceo};
  static const _bosses = {AppRole.gmSales, AppRole.ceo};
  static const _mayDo = {
    'sales.create_lead': _sellers,
    'sales.assign_lead': {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales},
    'sales.manage_prices': {..._bosses, AppRole.finance},
    'sales.manage_gst': {..._bosses, AppRole.finance},
    'sales.set_targets': _bosses,
    'sales.manage_tenders': {..._bosses, AppRole.coordinator},
    'customers.manage_master': {..._bosses, AppRole.coordinator},
    'leave.configure': {AppRole.hr, AppRole.ceo},
    'leave.grant': {AppRole.hr, AppRole.ceo},
    'sales.verify_visit_gm': {AppRole.gmSales},
    'sales.verify_visit_hr': {AppRole.hr},
    'sales.manage_workflow': _bosses,
    'sales.approve_lead': _bosses,
    'sales.manage_directory': _bosses,
    'users.manage': _runners,
    'org.configure': _runners,
    'roles.manage': _runners,
    'billing.read': _runners,
    'admin.console': _runners,
    'test.manage': {AppRole.admin},
    'tasks.assign': {AppRole.salesManager, AppRole.gmSales, AppRole.finance, AppRole.hr,
      AppRole.ceo},
    'tasks.read_all': {AppRole.ceo},
    'sales.read_all_leads': _bosses,
  };

  /// Notifications not read yet.
  int get unread =>
      rowsOf((store as SampleStore).notifications).where((n) => n['read'] != true).length;

  /// Null on a test server, where "View as" says who is asking.
  Accounts? get accounts => _accounts;
  final _accounts = SampleAccounts();
  bool get canViewAs => true;

  /// The picture of whoever uses the app. Kept on this phone only.
  int? get picture => _pictures[role] ?? (role == AppRole.salesManager ? 4 : null);
  final _pictures = <AppRole, int>{};

  /// Null goes back to the first picture.
  void choosePicture(int? picture) {
    picture == null ? _pictures.remove(role) : _pictures[role] = picture;
    notifyListeners();
  }

  /// Set while a test account of the company is signed in.
  TestRoom? get testRoom => null;
  Future<String?> switchTo(String id) async => null;
  Future<void> backToMe() async {}

  /// Signed in, but the administrator has given no role yet.
  bool get waitsForRole => false;

  /// Set until a new person has gone through the welcome pages.
  Welcome? welcome;

  /// Records one step of the welcome: identity, terms or password-skipped.
  Future<String?> welcomeStep(String step) async => null;
  void finishWelcome() {
    welcome = null;
    setTouring(true);
  }

  /// Tells the administrators, and signs out.
  Future<String?> notMe() async {
    await signOut();
    return null;
  }

  Future<String?> changePassword(String now, String next) async => null;

  /// Asks the phone for notifications, location or camera.
  Future<bool> allow(String what) async => true;

  /// Writes down what a person says, until they stop. Null when it cannot.
  Future<String?> listen(ValueChanged<String> soFar) async {
    soFar('What is planned for today?');
    return 'What is planned for today?';
  }

  /// Says it aloud. Done when it is finished or stopped. False when it cannot.
  Future<bool> readAloud(String text) async => true;
  Future<void> stopReading() async {}

  /// A page of the website, such as the terms. Empty in the samples.
  String webPage(String name) => '';

  /// After the sign-in page.
  void signedInNow() => notifyListeners();
  Future<void> signOut() async {
    await accounts?.signOut();
    tab = 0;
    notifyListeners();
  }

  /// Null when it is not known.
  double? get leaveLeft => 8;
  String get person => role.person;

  /// The server's id of this person.
  String get personId => role.person;
  String get place => role.place;
  List<Staff> get team => staff;
  late final Map<String, int> _prices = {...machinePrices};
  Map<String, int> get prices => _prices;
  List<Period> get numbers => periods;
  List<String> get machineNames => prices.keys.toList();

  /// How a visit's report names the machines, for the server.
  Map<String, dynamic> machinesSaid(Map<String, (int, int?)> wishes) => {
        'machineInterests': [
          for (final w in wishes.entries)
            {'modelId': w.key, 'quantity': w.value.$1, 'expectedPrice': w.value.$2},
        ],
      };

  /// Nothing can be shown before the first load.
  bool get ready => true;
  bool get busy => false;
  String? get problem => null;
  Future<void> refresh() async {}

  Future<VisitPhoto?> takePhoto() async => const VisitPhoto();
  Future<PdfFile?> choosePdf(String customer) async =>
      PdfFile('${customer.split(' ').first}-quotation.pdf');

  /// Both throw an ApiProblem with words to show.
  Future<SitePlace> hereNow() async =>
      const SitePlace('Where you are now', 23.3441, 85.3096);
  Future<SitePlace> placeAt(double latitude, double longitude) async =>
      SitePlace('Kanke Road, Ranchi', latitude, longitude, street: 'Kanke Road',
          area: 'Morabadi', town: 'Ranchi', district: 'Ranchi', pin: '834008');
  Future<List<SitePlace>> findPlaces(String words) async => [
        SitePlace('$words, Ranchi', 23.16, 85.59,
            town: words, district: 'Ranchi', pin: '835204'),
      ];

  /// [from] is camera, gallery or pdf.
  /// An Excel or CSV list from the phone.
  Future<PaperFile?> chooseList() async => PaperFile('list.csv', 'text/csv',
      Uint8List.fromList('Model,Category,Version\nHaul Truck 60,Trucks,60 t\n'.codeUnits));
  /// Asks where to keep a file. False when the person went back.
  Future<bool> keepFile(String name, Uint8List bytes) async => true;
  Future<PaperFile?> choosePaper(String from, String name) async =>
      PaperFile('$name.jpg', 'image/jpeg', Uint8List(0));

  /// Where the photo of a visit can be seen. Null shows the drawing.
  Future<String?> photoOf(VisitProof proof) async => null;
  Future<String?> openCheckedPaper(String id) async =>
      'These are samples, so there is no paper to open.';
  Future<String?> openPaper(JoiningPapers of, String paper) async =>
      'These are samples, so there is no $paper to open.';

  /// The same lead after the list was loaded again.
  Lead leadNow(Lead l) => _changed[l] ?? l;
  final _changed = <Lead, Lead>{};

  /// Also by the name it had before.
  Lead? leadHere(Object? id) =>
      [...leads, ...lostLeads].where((l) => l.id == id).firstOrNull;
  Lead leadCalled(String id) =>
      [...leads, ...lostLeads].where((l) => l.id == id).firstOrNull ??
      _changed.entries.firstWhere((e) => e.key.id == id).value;

  /// The samples' own way to keep a corrected lead.
  void changeLead(String id, Map<String, dynamic> to) {
    final old = leadCalled(id);
    final cr = to['estimatedValue'] as num?, machines = to['machines'] as List?;
    final now = Lead(
        customer: to['customerName'] ?? old.customer,
        contact: to['contactPerson'] ?? old.contact,
        phone: to['contactNo'] ?? old.phone,
        place: to['town'] ?? old.place,
        machine: machines == null ? old.machine : machineText([
          for (final m in machines) QuoteLine('${m['modelId']}', m['quantity'] as int, null),
        ]),
        value: cr == null ? old.value : shortRupees(cr * 1e7),
        lakh: cr == null ? old.lakh : (cr * 100).round(),
        step: old.step, need: old.need, next: old.next, visitTime: old.visitTime);
    now
      ..addedBy = old.addedBy
      ..about = to['title'] == null || to['title'] == now.customer ? old.about : '${to['title']}';
    leads[leads.indexOf(old)] = now;
    _changed.updateAll((_, l) => l == old ? now : l);
    _changed[old] = now;
    for (final e in events) {
      if (e.lead == old) e.lead = now;
    }
  }

  /// The dealership being worked in. Null is all of them.
  String? workplace;

  /// Some people work for more than one dealership.
  bool get placesToChoose =>
      role == AppRole.ceo || role == AppRole.admin || role.isFinance || role == AppRole.hr;
  Future<List<Choice<String>>> workplaces() async => [
        const Choice('', 'All dealerships', '', Icons.apartment_rounded),
        for (final u in rowsOf((await store.get('/org') as Json)['units']))
          Choice('${u['id']}', '${u['name']}', '', Icons.storefront_rounded),
      ];
  void workAt(String? id, String name) {
    workplace = id == null ? null : name;
    saves++;
    notifyListeners();
  }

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
  int visitsTarget = 20, machinesSold = 3, machinesTarget = 5;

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
      next: 'Waiting for the GM to check the bank\'s order'),
  ];

  /// Kept apart, so they are never counted as open business.
  final List<Lead> lostLeads = [];

  List<TaskItem> get tasks => _tasks[role] ??= [];
  List<DayEvent> get events => _events[role] ??= [];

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
    workplace = null;
    tab = 0;
    notifyListeners();
  }

  Future<String?> askLeave(String kind, DateTime first, int count, String why) async {
    final who = role;
    final from = shortDate(first), days = count == 1 ? '1 day' : '$count days';
    leaveAsked[who] = '$kind from $from, waiting for your manager';
    // The GM decides for the sales team. Others go to their own manager.
    if (who == AppRole.salesManager || who == AppRole.coordinator) {
      _work[AppRole.gmSales]!.add(WorkItem(
          AppPage.approvals, 'Leave', who.person, '$kind, $days from $from',
          'Open', _yesNo,
          facts: [('Role', who.label), ('Leave', kind), ('From', from), ('For', days),
            ('Why', why)],
          onDone: (yes, _) => leaveAsked[who] = yes
              ? '$kind from $from, now with HR'
              : '$kind from $from was not approved'));
    }
    notifyListeners();
    return null;
  }

  List<WorkItem> get allWork =>
      _work[role == AppRole.financeStaff ? AppRole.finance : role] ?? const [];
  List<WorkItem> workOn(AppPage page) =>
      allWork.where((w) => w.page == page).toList();
  List<WorkItem> get openWork => [
        if (role == AppRole.hr && waitingOn(AppPage.attendance) > 0)
          WorkItem(AppPage.attendance, '', 'Mark attendance',
              '${waitingOn(AppPage.attendance)} people are not marked yet', 'Mark', const [],
              icon: Icons.how_to_reg_rounded, job: const GoTo(AppPage.attendance)),
        ...allWork.where((w) => w.result == null),
      ];

  /// The number on a menu button.
  int waitingOn(AppPage page) => page == AppPage.attendance
      ? isDayOff(today)
          ? 0
          : team.where((s) => markOn(0, s.key) == null).length
      : workOn(page).where((w) => w.result == null).length;

  /// What fits on Home: a few of each kind of page, so none hides another.
  List<WorkItem> get topWork {
    final pages = {for (final w in openWork) w.page};
    return [
      for (final p in pages)
        ...openWork.where((w) => w.page == p).take(pages.length > 1 ? 2 : 4),
    ];
  }

  Future<String?> decide(WorkItem item, bool yes, String result,
      [String reason = '']) async {
    item.result = result;
    if (item.job case final Deal d when yes) d.received += d.arrived;
    item.onDone?.call(yes, reason);
    notifyListeners();
    return null;
  }

  // ---- Attendance ----

  static bool isDayOff(DateTime day) => day.weekday == DateTime.sunday;

  /// What HR saved, by how many days ago. Earlier days are already done.
  final Map<int, Map<String, DayMark>> _marks = {0: {...markedEarly}};

  /// Loads the marks of an earlier day, if they are not here yet.
  Future<String?> openDay(int daysAgo) async => null;

  DayMark? markOn(int daysAgo, String person) {
    final saved = _marks[daysAgo]?[person];
    return saved ?? (daysAgo == 0 ? null : DayMark.present);
  }

  Future<String?> saveMarks(int daysAgo, Map<String, DayMark> marks) async {
    (_marks[daysAgo] ??= {}).addAll(marks);
    notifyListeners();
    return null;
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

  Quote? quoteOf(Lead l) =>
      quotes.where((q) => q.customer == l.customer).firstOrNull;

  WorkItem _quoteItem(Quote q) => WorkItem(AppPage.quotations, 'To prepare', q.customer,
      '${q.machines}, asked ${q.asked}', 'Prepare', const [], late: q.late, job: q);
  /// The GST rate of today, and what insurance usually costs for a machine.
  Future<({num? gst, int? insurance})> usualPrices(String machine) async {
    final rate = rowsOf(await store.get('/sales/gst-rates')).first['ratePercent'] as num;
    return (gst: rate, insurance: null);
  }

  WorkItem itemFor(Quote q) =>
      _work[AppRole.coordinator]!.firstWhere((w) => w.job == q);

  Future<String?> quotationReady(WorkItem item, Quote q, PdfFile pdf) {
    q.status = QuoteStatus.ready;
    leads.where((l) => l.customer == q.customer).firstOrNull
      ?..need = LeadNeed.shareQuotation
      ..next = 'Quotation is ready to share';
    return decide(item, true, 'Ready to share');
  }

  Future<String?> toggleTask(TaskItem t) async {
    t.done = !t.done;
    notifyListeners();
    return null;
  }

  Future<String?> bookVisit(Lead l, DateTime day, int minutes, {String about = ''}) async {
    final event =
        DayEvent(day, minutes, 'Visit ${l.customer}', l.place, lead: l)..note = about;
    events.add(event);
    l
      ..need = LeadNeed.nothing
      ..visitTime = event.time
      ..next = 'Visit booked for ${shortDate(day)} at ${event.time}';
    notifyListeners();
    return null;
  }

  /// Books the new day, and only then lets go of the old one.
  Future<String?> moveVisit(Lead l, DayEvent old, DateTime day, int minutes,
      {String about = ''}) async {
    events.remove(old);
    return bookVisit(l, day, minutes, about: about);
  }

  Future<String?> visitLogged(Lead l, VisitReport details,
      {required bool wantsQuotation,
      required List<(String, String)> report}) async {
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
    return null;
  }

  /// The Sales Manager asks; it lands on the Coordinator's desk.
  Future<String?> quotationAsked(Lead l, Quote q) async {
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
    return null;
  }

  Future<String?> quotationShared(Lead l) async {
    quoteOf(l)?.status = QuoteStatus.shared;
    l
      ..need = LeadNeed.finalPrice
      ..next = 'Quotation shared. Agree on the final price';
    notifyListeners();
    return null;
  }

  // ---- From the final price to the order ----

  Future<String?> agreePrice(Lead l) async {
    _move(l, LeadNeed.handOver, 'Final price agreed. Hand it to Finance', LeadStep.price);
    return null;
  }

  /// No [amount] means a bank pays for it.
  Future<String?> handOver(Lead l, {int? amount, DateTime? day}) async {
    if (amount == null) {
      _move(l, LeadNeed.bankOrder, 'Add the bank\'s order when it comes', LeadStep.finance);
      return null;
    }
    final d = Deal(customer: l.customer, machine: l.machine, dealership: 'Raipur',
        by: person, price: l.lakh * 100000, expected: amount, step: DealStep.advance);
    deals.add(d);
    _work[AppRole.finance]!.add(_dealItem(1, d));
    _move(l, LeadNeed.nothing, 'Waiting for Finance to confirm the advance',
        LeadStep.finance);
    return null;
  }

  Future<String?> addBankOrder(Lead l, PdfFile order) async {
    _work[AppRole.gmSales]!.add(WorkItem(AppPage.approvals, 'Bank orders', l.customer,
        '${l.value}, added by $person', 'Open', _yesNo,
        facts: [('Machine', l.machine), ('Value', l.value), ('Paper', order.name)],
        onDone: (yes, _) => yes
            ? _move(l, LeadNeed.nothing, 'The GM approved the bank\'s order. Order won',
                LeadStep.won)
            : _move(l, LeadNeed.bankOrder, 'The bank\'s order was sent back. Add it again',
                LeadStep.finance)));
    _move(l, LeadNeed.nothing, 'Waiting for the GM to check the bank\'s order',
        LeadStep.finance);
    return null;
  }

  Future<String?> loseLead(Lead l, String why) async {
    leads.remove(l);
    lostLeads.add(l
      ..lost = true
      ..need = LeadNeed.nothing
      ..next = 'Lost: $why');
    notifyListeners();
    return null;
  }

  void _move(Lead l, LeadNeed need, String next, LeadStep step) {
    l
      ..need = need
      ..next = next
      ..step = step;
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

  /// Paid by a bank: the GM checks the bank's order, and Finance only follows.
  List<Deal> get withBank =>
      deals.where((d) => d.step == DealStep.bank && d.left > 0).toList();

  WorkItem _dealItem(int i, Deal d) => WorkItem(
      AppPage.payments, '', d.customer,
      switch (d.step) {
        DealStep.advance => 'Confirm the ${shortRupees(d.expected)} advance',
        DealStep.bank => '',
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
      WorkItem(AppPage.approvals, 'Bank orders', 'Arpa Aggregates',
          '₹2.40 Cr, added by Rajat Sharma', 'Open', _yesNo,
          facts: [('Machine', '1 crusher plant'), ('Price', '₹2.40 Cr'),
            ('Added by', 'Rajat Sharma')],
          paper: () async => 'These are samples, so there is no PDF to open.',
          onDone: (yes, _) {
            if (!yes) return;
            final d = deals.firstWhere((d) => d.customer == 'Arpa Aggregates');
            d.received = d.price;
            leads.last.next = 'The GM approved the bank\'s order. Order won';
          }),
      WorkItem(AppPage.approvals, 'Leave', 'Farah Ali',
          'Sick leave, 2 days', 'Open', _yesNo,
          facts: [('Role', 'Sales Manager'), ('From', shortDate(inDays(1))),
            ('For', '2 days'), ('Leave left', '6 days')]),
    ],
    AppRole.finance: [
      for (final (i, d) in deals.indexed)
        if (d.step != DealStep.bank) _dealItem(i, d),
    ],
    AppRole.hr: [
      WorkItem(AppPage.approvals, 'Leave', 'Rohit Verma',
          'Casual leave, manager said yes', 'Open', _yesNo,
          facts: [('Role', 'Finance Executive'), ('From', shortDate(inDays(4))),
            ('For', '1 day'), ('Leave left', '5 days')]),
      WorkItem(AppPage.approvals, 'Joining papers', 'Anjali Rathore',
          '4 papers to check', 'Check', const [],
          job: JoiningPapers('Anjali Rathore', 'Service engineer, joins on Monday',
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
    AppRole.financeStaff: [
      TaskItem('File the Hasdeo invoice', 'From Vikram, Finance', 'Today, 4:00 pm',
          TaskGroup.today, 16 * 60),
    ],
    AppRole.admin: [
      TaskItem('Give logins to the new Bhilai team', 'From the CEO', 'Today, 4:00 pm',
          TaskGroup.today, 16 * 60),
    ],
    AppRole.staff: [
      TaskItem('Service the mixer at Siltara', 'From Meera, GM Sales', 'Today, 2:00 pm',
          TaskGroup.today, 14 * 60),
      TaskItem('Count the spare filters', 'Added by you', shortDate(inDays(1)),
          TaskGroup.later),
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

  Stat get taskStat {
    final finished = tasks.length - openTasks;
    return Stat('Tasks', '$finished', ' / ${tasks.length}',
        share(finished, tasks.length), AppColors.amber,
        lateTasks > 0 ? '$lateTasks late' : 'done',
        AppPage.tasks, warn: lateTasks > 0);
  }

  Stat leftStat(String name, AppPage page) {
    final all = workOn(page).length, open = waitingOn(page);
    final late = openWork.where((w) => w.page == page && w.late).length;
    return Stat(name, '$open', ' waiting', all == 0 ? 1 : (all - open) / all,
        AppColors.blue,
        open == 0 ? 'all clear' : late > 0 ? '$late late' : 'for you', page,
        warn: late > 0);
  }

  Stat get markedStat {
    final marked = team.length - waitingOn(AppPage.attendance);
    return Stat('Marked', '$marked', ' / ${team.length}',
        share(marked, team.length), AppColors.green, 'today', AppPage.attendance);
  }

  /// The three numbers on Home.
  List<Stat> get stats {
    const blue = AppColors.blue, green = AppColors.green, amber = AppColors.amber;
    final work = taskStat;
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
          leftStat('Quotations', AppPage.quotations),
          Stat('Shared', '${17 + quotes.where((q) => q.status == QuoteStatus.shared).length}',
              '', .72, green, 'this month', AppPage.quotations),
          work,
        ],
      AppRole.gmSales => [
          leftStat('Approvals', AppPage.approvals),
          const Stat('Sold', '11', ' / 18', 11 / 18, green, 'team, this month',
              AppPage.sales),
          const Stat('Visits', '52', ' / 80', 52 / 80, amber, 'team, this month',
              AppPage.sales),
        ],
      AppRole.finance || AppRole.financeStaff => [
          leftStat('Payments', AppPage.payments),
          const Stat('Received', '₹4.6', ' Cr', .7, green, 'this month',
              AppPage.payments),
          work,
        ],
      AppRole.hr => [
          markedStat,
          leftStat('Approvals', AppPage.approvals),
          work,
        ],
      AppRole.ceo => [
          const Stat('Sales', '₹9.2', ' Cr', 9.2 / 14, green, 'goal ₹14 Cr',
              AppPage.analytics),
          const Stat('Sold', '16', ' / 25', 16 / 25, blue, 'machines',
              AppPage.analytics),
          leftStat('Approvals', AppPage.approvals),
        ],
      AppRole.staff || AppRole.admin => [work],
    };
  }

  /// Lists to read under the work.
  List<Facts> get facts => switch (role) {
        AppRole.salesManager || AppRole.staff || AppRole.admin => const [],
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
        AppRole.finance || AppRole.financeStaff => [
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
