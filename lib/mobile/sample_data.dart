import 'package:flutter/material.dart';

import 'dates.dart';

/// Made-up data for the design samples. Nothing here is a real customer, and
/// nothing is sent anywhere. The finished app reads the same shapes from the
/// APEPS server.

enum LeadStep {
  visit('Visit'),
  quotation('Quotation'),
  payment('Payment'),
  sold('Sold');

  const LeadStep(this.label);
  final String label;
}

/// The one thing a lead needs from the person holding the phone.
enum LeadNeed { bookVisit, redoVisit, shareQuotation, logVisit, nothing }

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
  static const personName = 'Rajat Sharma';
  static const firstName = 'Rajat';
  static const jobRole = 'Sales Manager';
  static const place = 'Mining · Raipur';

  static final DateTime today = DateUtils.dateOnly(nowInIndia());
  static DateTime inDays(int days) =>
      DateTime(today.year, today.month, today.day + days);

  /// The open tab: Home, Sales, Tasks or Calendar.
  int tab = 0;
  bool touring = false;
  String? checkedInAt;
  bool guideCardHidden = false;
  final Set<String> guidesDone = {};

  /// Visits count once the GM and HR have approved them.
  final int visitsCounted = 14;
  int visitsWaiting = 0;
  final int visitsTarget = 20;
  final int machinesSold = 3;
  final int machinesTarget = 5;

  final List<Lead> leads = [
    Lead(
      customer: 'Mahanadi Infra', contact: 'Suresh Patel',
      place: 'Siltara, Raipur', machine: '2 self-loading mixers',
      value: '₹74 lakh', lakh: 74, step: LeadStep.visit, need: LeadNeed.logVisit,
      next: 'Visit today at 11:00 am', visitTime: '11:00 am'),
    Lead(
      customer: 'Shivnath Minerals', contact: 'Anil Verma',
      place: 'Durg', machine: '1 drill rig',
      value: '₹1.85 Cr', lakh: 185, step: LeadStep.visit, need: LeadNeed.redoVisit,
      next: 'Sent back: the photo was not clear'),
    Lead(
      customer: 'Bastar Roadways', contact: 'Kavita Netam',
      place: 'Jagdalpur', machine: '1 excavator',
      value: '₹62 lakh', lakh: 62, step: LeadStep.quotation,
      need: LeadNeed.shareQuotation,
      next: 'Quotation is ready to share'),
    Lead(
      customer: 'Kelo Constructions', contact: 'Imran Khan',
      place: 'Raigarh', machine: '3 self-loading mixers',
      value: '₹1.10 Cr', lakh: 110, step: LeadStep.visit, need: LeadNeed.bookVisit,
      next: 'Needs a visit booked'),
    Lead(
      customer: 'Arpa Aggregates', contact: 'Deepa Rao',
      place: 'Bilaspur', machine: '1 crusher plant',
      value: '₹2.40 Cr', lakh: 240, step: LeadStep.payment, need: LeadNeed.nothing,
      next: 'Waiting for Finance to confirm the payment'),
  ];

  final List<TaskItem> tasks = [
    TaskItem('Send machine photos to Mahanadi Infra', 'From Meera, GM Sales',
        'Was due yesterday', TaskGroup.late),
    TaskItem('Collect GST papers from Bastar Roadways', 'From Finance',
        'Today, 4:00 pm', TaskGroup.today, 16 * 60),
    TaskItem('Update this month\'s visit plan', 'Added by you',
        'Today, 6:00 pm', TaskGroup.today, 18 * 60),
    TaskItem('Join the product training call', 'From HR',
        '${shortDate(inDays(2))}, 10:00 am', TaskGroup.later),
  ];

  late final List<DayEvent> events = [
    DayEvent(today, 11 * 60, 'Visit Mahanadi Infra', 'Siltara, Raipur',
        lead: leads.first),
    DayEvent(today, 16 * 60 + 30, 'Sales team meeting', 'Raipur office'),
    DayEvent(inDays(1), 15 * 60, 'Call Deepa Rao', 'Arpa Aggregates'),
    DayEvent(inDays(2), 10 * 60, 'Product training call', 'Online, 45 minutes'),
  ];

  List<DayEvent> eventsOn(DateTime day) =>
      events.where((e) => DateUtils.isSameDay(e.day, day)).toList()
        ..sort((a, b) => a.minutes.compareTo(b.minutes));

  List<Lead> get needsYou => leads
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

  void checkIn() {
    final now = nowInIndia();
    checkedInAt = clock(now.hour, now.minute);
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

  void visitLogged(Lead l) {
    visitsWaiting++;
    for (final e in events.where((e) => e.lead == l)) {
      e.done = true;
    }
    l
      ..need = LeadNeed.nothing
      ..next = 'The visit is with your GM to check';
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
}

class SampleScope extends InheritedNotifier<SampleModel> {
  const SampleScope({super.key, required SampleModel model, required super.child})
      : super(notifier: model);

  static SampleModel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SampleScope>()!.notifier!;
}
