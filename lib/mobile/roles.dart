import 'package:flutter/material.dart';

/// Every place the menu can go to.
enum AppPage {
  home('Home', Icons.home_rounded, ''),
  sales('Sales', Icons.handshake_rounded, 'Customers and where each one stands'),
  leads('Leads', Icons.handshake_rounded, 'Every lead and where it stands'),
  quotations('Quotations', Icons.description_rounded, 'Prepare and hand over'),
  payments('Payments', Icons.account_balance_wallet_rounded, 'Confirm what arrived'),
  attendance('Attendance', Icons.how_to_reg_rounded, 'Mark the team for today'),
  approvals('Approvals', Icons.verified_rounded, 'What waits for your yes or no'),
  analytics('Analytics', Icons.bar_chart_rounded, 'How the company is doing'),
  tasks('Tasks', Icons.task_alt_rounded, 'Your work, late first'),
  calendar('Calendar', Icons.calendar_month_rounded, 'Visits, meetings and calls'),

  // Reached from More. These have no sample page yet.
  leave('Attendance and leave', Icons.how_to_reg_rounded, 'Your month, and leave left', false),
  targets('Targets', Icons.flag_rounded, 'Machines and visits per month', false),
  team('Team and targets', Icons.groups_rounded, 'People, visits and incentives', false),
  prices('Products and prices', Icons.sell_rounded, 'Machines, prices and GST', false),
  tenders('Tenders', Icons.public_rounded, 'New tenders to give out', false),
  customers('Customers', Icons.apartment_rounded, 'The full customer list', false),
  directory('Staff directory', Icons.badge_rounded, 'Each person\'s days and leave', false),
  leaveRules('Leave and shifts', Icons.tune_rounded, 'Leave allowed and shift times', false),
  notifications('Notifications', Icons.notifications_rounded, 'What happened while you were away', false),
  assistant('Ask APEPS', Icons.auto_awesome_rounded, 'Ask by typing or speaking', false),
  videos('How-to videos', Icons.play_circle_rounded, 'Sales, Finance and HR', false),
  people('My Hiralal', Icons.account_tree_rounded, 'Who reports to whom', false),
  profile('Profile', Icons.person_rounded, 'Your details and password', false),
  more('More', Icons.menu_rounded, '');

  const AppPage(this.label, this.icon, this.about, [this.ready = true]);
  final String label, about;
  final IconData icon;

  /// Whether the samples have this page yet.
  final bool ready;
}

/// Who is holding the phone. The finished app gets this, and what the person
/// may do, from the server.
enum AppRole {
  salesManager('Sales Manager', 'Rajat Sharma', 'Raipur',
      'Visits customers and closes deals',
      [AppPage.home, AppPage.sales, AppPage.tasks, AppPage.calendar],
      [AppPage.leave, AppPage.approvals, AppPage.targets, AppPage.prices]),
  coordinator('Sales Coordinator', 'Pooja Sahu', 'Raipur',
      'Prepares quotations and loads tenders',
      [AppPage.home, AppPage.quotations, AppPage.leads, AppPage.tasks],
      [AppPage.tenders, AppPage.customers, AppPage.prices, AppPage.calendar, AppPage.leave]),
  gmSales('GM - Sales', 'Meera Iyer', 'Raipur',
      'Runs the sales team',
      [AppPage.home, AppPage.sales, AppPage.approvals, AppPage.tasks],
      [AppPage.team, AppPage.tenders, AppPage.customers, AppPage.prices, AppPage.calendar, AppPage.leave]),
  finance('Finance Manager', 'Vikram Jain', 'All dealerships',
      'Confirms deals and payments',
      [AppPage.home, AppPage.payments, AppPage.tasks, AppPage.calendar],
      [AppPage.customers, AppPage.prices, AppPage.leave]),
  hr('HR & Admin Manager', 'Neha Gupta', 'All dealerships',
      'Attendance, leave and documents',
      [AppPage.home, AppPage.attendance, AppPage.approvals, AppPage.tasks],
      [AppPage.directory, AppPage.leaveRules, AppPage.calendar]),
  ceo('Managing Director / CEO', 'Arvind Mehta', 'Whole company',
      'Sees everything, final approvals',
      [AppPage.home, AppPage.sales, AppPage.approvals, AppPage.analytics],
      [AppPage.tasks, AppPage.calendar]);

  const AppRole(this.label, this.person, this.place, this.about, this._bar,
      this._more);
  final String label, person, place, about;
  final List<AppPage> _bar, _more;

  String get firstName => person.split(' ').first;

  /// Four buttons, then More.
  List<AppPage> get bar => [..._bar, AppPage.more];

  /// What More lists for this role, then what everyone has.
  List<AppPage> get moreOwn => _more;
  static const moreEveryone = [
    AppPage.notifications,
    AppPage.assistant,
    AppPage.videos,
    AppPage.people,
    AppPage.profile,
  ];

  /// HR marks everyone's attendance. HR and the CEO are not marked.
  bool get isMarked => this != hr && this != ceo;

  /// Only the person who visits customers can book and log visits.
  bool get visits => this == salesManager;
}
