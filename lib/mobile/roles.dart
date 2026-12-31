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

  // Reached from More.
  leave('Attendance and leave', Icons.how_to_reg_rounded, 'Your month, and leave left'),
  targets('Targets', Icons.flag_rounded, 'Machines and visits per month'),
  team('Team and targets', Icons.groups_rounded, 'People, visits and incentives'),
  prices('Products and prices', Icons.sell_rounded, 'Machines, prices and GST'),
  tenders('Tenders', Icons.public_rounded, 'New tenders to give out'),
  customers('Customers', Icons.apartment_rounded, 'The full customer list'),
  paperwork('Paperwork', Icons.receipt_long_rounded, 'Registration and invoice of each deal'),
  myPapers('My papers', Icons.folder_shared_rounded, 'Photo, marksheet, Aadhaar and PAN'),
  directory('Staff directory', Icons.badge_rounded, 'Each person\'s days and leave'),
  leaveRules('Leave and shifts', Icons.tune_rounded, 'Leave allowed and shift times'),
  notifications('Notifications', Icons.notifications_rounded, 'What happened while you were away'),
  assistant('Ask APEPS', Icons.auto_awesome_rounded, 'Ask by typing or speaking'),
  videos('How-to videos', Icons.play_circle_rounded, 'Sales, Finance and HR'),
  people('My Hiralal', Icons.account_tree_rounded, 'Who reports to whom'),
  profile('Profile', Icons.person_rounded, 'Your details and password'),
  more('More', Icons.menu_rounded, '');

  const AppPage(this.label, this.icon, this.about);

  /// Fits under the icon in the bottom bar.
  String get tab => this == leave ? 'Leave' : label;
  final String label, about;
  final IconData icon;
}

/// Who is holding the phone. The finished app gets this, and what the person
/// may do, from the server.
enum AppRole {
  salesManager('Sales Manager', 'Rajat Sharma', 'Raipur',
      'Visits customers and closes deals',
      [AppPage.home, AppPage.sales, AppPage.tasks, AppPage.calendar],
      [AppPage.leave, AppPage.approvals, AppPage.targets, AppPage.customers,
        AppPage.prices, AppPage.myPapers]),
  coordinator('Sales Coordinator', 'Pooja Sahu', 'Raipur',
      'Prepares quotations and loads tenders',
      [AppPage.home, AppPage.quotations, AppPage.leads, AppPage.tasks],
      [AppPage.tenders, AppPage.customers, AppPage.prices, AppPage.calendar, AppPage.leave,
        AppPage.myPapers]),
  gmSales('GM - Sales', 'Meera Iyer', 'Raipur',
      'Runs the sales team',
      [AppPage.home, AppPage.sales, AppPage.approvals, AppPage.tasks],
      [AppPage.team, AppPage.tenders, AppPage.customers, AppPage.prices, AppPage.calendar, AppPage.leave,
        AppPage.myPapers]),
  finance('Finance Manager', 'Vikram Jain', 'All dealerships',
      'Confirms deals and payments',
      [AppPage.home, AppPage.payments, AppPage.tasks, AppPage.calendar],
      [AppPage.paperwork, AppPage.customers, AppPage.prices, AppPage.leave,
        AppPage.myPapers]),
  financeStaff('Finance Executive', 'Rohit Verma', 'All dealerships',
      'Records payments and paperwork',
      [AppPage.home, AppPage.payments, AppPage.tasks, AppPage.calendar],
      [AppPage.paperwork, AppPage.customers, AppPage.prices, AppPage.leave,
        AppPage.myPapers]),
  hr('HR & Admin Manager', 'Neha Gupta', 'All dealerships',
      'Attendance, leave and documents',
      [AppPage.home, AppPage.attendance, AppPage.approvals, AppPage.tasks],
      [AppPage.directory, AppPage.leaveRules, AppPage.calendar]),
  ceo('Managing Director / CEO', 'Arvind Mehta', 'Whole company',
      'Sees everything, final approvals',
      [AppPage.home, AppPage.sales, AppPage.approvals, AppPage.analytics],
      [AppPage.tasks, AppPage.team, AppPage.tenders, AppPage.customers, AppPage.prices,
        AppPage.directory, AppPage.leaveRules, AppPage.calendar]),
  staff('Team member', 'Deepak Nishad', 'Raipur',
      'Service, stores, drivers and others',
      [AppPage.home, AppPage.tasks, AppPage.calendar, AppPage.leave],
      [AppPage.myPapers]);

  const AppRole(this.label, this.person, this.place, this.about, this._bar,
      this._more);
  final String label, person, place, about;
  final List<AppPage> _bar, _more;

  String get firstName => person.split(' ').first;

  /// From the server's name for the role. Null when nobody has given one yet.
  static AppRole? fromCode(String code) => switch (code) {
        'sales_manager' => salesManager,
        'sales_executive' => coordinator,
        'gm_sales' => gmSales,
        'finance_manager' => finance,
        'finance_executive' => financeStaff,
        'hr_manager' => hr,
        'ceo' => ceo,
        'pending' || '' => null,
        _ => staff,
      };

  bool get isFinance => this == finance || this == financeStaff;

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
