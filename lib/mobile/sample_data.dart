import 'package:flutter/material.dart';

/// Made-up data for the design samples. Nothing here is a real customer, and
/// nothing is sent anywhere. The finished app reads the same shapes from the
/// APEPS server.

enum LeadStep { visit, quotation, payment, won }

/// The one thing a lead needs from the person holding the phone.
enum LeadNeed { bookVisit, redoVisit, shareQuotation, logVisit, nothing }

class Lead {
  Lead({
    required this.customer,
    required this.contact,
    required this.place,
    required this.machine,
    required this.value,
    required this.step,
    required this.need,
    required this.next,
    this.visitTime,
  });

  final String customer, contact, place, machine, value;
  LeadStep step;
  LeadNeed need;

  /// What happens next, in one plain sentence.
  String next;
  String? visitTime;
}

class TaskItem {
  TaskItem(this.title, this.from, this.due, {this.late = false});
  final String title, from, due;
  final bool late;
  bool done = false;
}

class SampleModel extends ChangeNotifier {
  static const personName = 'Rajat Sharma';
  static const firstName = 'Rajat';
  static const jobRole = 'Sales Manager';
  static const place = 'Mining · Raipur';

  TimeOfDay? checkedInAt;
  bool guideCardHidden = false;
  final Set<String> guidesDone = {};
  int visitsDone = 14;
  final int visitsTarget = 20;
  final int machinesSold = 3;
  final int machinesTarget = 5;

  final List<Lead> leads = [
    Lead(
      customer: 'Mahanadi Infra', contact: 'Suresh Patel',
      place: 'Siltara, Raipur', machine: '2 self-loading mixers',
      value: '₹74 lakh', step: LeadStep.visit, need: LeadNeed.logVisit,
      next: 'Visit today at 11:00 am', visitTime: '11:00 am'),
    Lead(
      customer: 'Shivnath Minerals', contact: 'Anil Verma',
      place: 'Durg', machine: '1 drill rig',
      value: '₹1.85 Cr', step: LeadStep.visit, need: LeadNeed.redoVisit,
      next: 'Your GM sent the visit back: the photo was not clear'),
    Lead(
      customer: 'Bastar Roadways', contact: 'Kavita Netam',
      place: 'Jagdalpur', machine: '1 excavator',
      value: '₹62 lakh', step: LeadStep.quotation,
      need: LeadNeed.shareQuotation,
      next: 'The quotation is ready to share with the customer'),
    Lead(
      customer: 'Kelo Constructions', contact: 'Imran Khan',
      place: 'Raigarh', machine: '3 self-loading mixers',
      value: '₹1.10 Cr', step: LeadStep.visit, need: LeadNeed.bookVisit,
      next: 'Needs a visit booked'),
    Lead(
      customer: 'Arpa Aggregates', contact: 'Deepa Rao',
      place: 'Bilaspur', machine: '1 crusher plant',
      value: '₹2.40 Cr', step: LeadStep.payment, need: LeadNeed.nothing,
      next: 'Waiting for Finance to confirm the payment'),
  ];

  final List<TaskItem> tasks = [
    TaskItem('Send machine photos to Mahanadi Infra', 'From Meera, GM Sales',
        'Was due yesterday', late: true),
    TaskItem('Collect GST papers from Bastar Roadways', 'From Finance',
        'Today, 4:00 pm'),
    TaskItem('Update this month\'s visit plan', 'Added by you',
        'Today, 6:00 pm'),
    TaskItem('Join the product training call', 'From HR', 'Friday, 10:00 am'),
  ];

  List<Lead> get needsYou => leads
      .where((l) => l.need != LeadNeed.nothing && l.need != LeadNeed.logVisit)
      .toList();

  Lead? get nextVisit =>
      leads.where((l) => l.need == LeadNeed.logVisit).firstOrNull;

  int get openTasks => tasks.where((t) => !t.done).length;
  int get lateTasks => tasks.where((t) => t.late && !t.done).length;

  void checkIn() {
    checkedInAt = TimeOfDay.now();
    notifyListeners();
  }

  void toggleTask(TaskItem t) {
    t.done = !t.done;
    notifyListeners();
  }

  void bookVisit(Lead l, String day, String time) {
    l
      ..need = LeadNeed.nothing
      ..visitTime = time
      ..next = 'Visit booked for $day at $time';
    notifyListeners();
  }

  void visitLogged(Lead l) {
    if (l.need == LeadNeed.logVisit) visitsDone++;
    l
      ..need = LeadNeed.nothing
      ..next = 'Visit is with your GM to check';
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
