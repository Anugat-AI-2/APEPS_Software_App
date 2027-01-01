import 'package:flutter/material.dart';

import 'roles.dart';

class GuideStep {
  const GuideStep(this.icon, this.title, this.text);
  final IconData icon;
  final String title, text;
}

class Guide {
  const Guide({
    required this.id,
    required this.title,
    required this.icon,
    required this.place,
    required this.steps,
    this.words = '',
    this.roles,
  });

  /// Who does this job. Null is everyone.
  final Set<AppRole>? roles;
  final String id, title;
  final IconData icon;

  /// Where "Take me there" goes at the end.
  final AppPage place;
  final List<GuideStep> steps;

  /// Extra words a person might type when looking for this.
  final String words;

  String get length => '${steps.length} steps';

  bool matches(String query) {
    final text = '$title $words'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .every(text.contains);
  }
}

const guides = <Guide>[
  Guide(
    id: 'leave', title: 'Apply for leave',
    icon: Icons.beach_access_outlined, place: AppPage.leave,
    roles: {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales, AppRole.finance,
      AppRole.financeStaff, AppRole.staff},
    words: 'attendance holiday sick casual present absent day off',
    steps: [
      GuideStep(Icons.how_to_reg_outlined, 'Check your attendance',
          'HR marks it each day. It is the first card on Home.'),
      GuideStep(Icons.touch_app_outlined, 'Tap "Apply leave"',
          'Choose the kind of leave, the first day and how many days.'),
      GuideStep(Icons.mark_email_read_outlined, 'Wait for a yes',
          'Your manager decides first, then HR. The card shows where it is.'),
    ],
  ),
  Guide(
    id: 'book', title: 'Book a visit',
    icon: Icons.event_available_outlined, place: AppPage.sales,
    roles: {AppRole.salesManager},
    words: 'schedule meeting customer site plan lead',
    steps: [
      GuideStep(Icons.trending_up_rounded, 'Open Sales',
          'Customers who need a visit are at the top.'),
      GuideStep(Icons.event_outlined, 'Tap "Book visit"',
          'Choose the day and the time that suits the customer.'),
      GuideStep(Icons.notifications_active_outlined, 'We remind you',
          'The visit appears in your Calendar and on Home that morning.'),
    ],
  ),
  Guide(
    id: 'log', title: 'Log a visit so it counts',
    icon: Icons.photo_camera_outlined, place: AppPage.home,
    roles: {AppRole.salesManager},
    words: 'photo proof report site place location sent back',
    steps: [
      GuideStep(Icons.place_outlined, 'Do it at the site',
          'The app adds the place by itself, so log the visit before you leave.'),
      GuideStep(Icons.photo_camera_outlined, 'Take one clear photo',
          'Show the site or the machine. A dark or blurred photo is sent back.'),
      GuideStep(Icons.edit_note_rounded, 'Say how it went',
          'Tap one answer. Then who you met, and how interested they are.'),
      GuideStep(Icons.verified_outlined, 'Your GM checks it',
          'Then HR approves it, and the visit counts for your month.'),
    ],
  ),
  Guide(
    id: 'quote', title: 'Get and share a quotation',
    icon: Icons.request_quote_outlined, place: AppPage.sales,
    roles: {AppRole.salesManager},
    words: 'price pdf whatsapp send customer rate',
    steps: [
      GuideStep(Icons.request_quote_outlined, 'Ask for it',
          'After a visit, tap Ask. Your Sales Coordinator prepares it.'),
      GuideStep(Icons.notifications_none_rounded, 'Wait for "ready to share"',
          'It shows on Home under "Needs you".'),
      GuideStep(Icons.visibility_outlined, 'Check the machine and price',
          'Open the customer and read it once before you send it.'),
      GuideStep(Icons.share_outlined, 'Tap "Share quotation"',
          'Send it on WhatsApp. The app keeps a note that you shared it.'),
    ],
  ),
  Guide(
    id: 'task', title: 'Finish a task',
    icon: Icons.task_alt_rounded, place: AppPage.tasks,
    words: 'complete done work todo late',
    steps: [
      GuideStep(Icons.checklist_rounded, 'Open Tasks',
          'Late work is at the top, then today, then later.'),
      GuideStep(Icons.radio_button_unchecked_rounded, 'Tap the circle',
          'The person who gave you the task can see it is done. '
          'Tapped by mistake? Tap Undo.'),
    ],
  ),
  Guide(
    id: 'prepare', title: 'Prepare a quotation',
    icon: Icons.description_outlined, place: AppPage.quotations,
    roles: {AppRole.coordinator}, words: 'desk price pdf ready',
    steps: [
      GuideStep(Icons.inbox_outlined, 'Open Quotations',
          'The ones asked for are under "To prepare".'),
      GuideStep(Icons.fact_check_outlined, 'Check the details',
          'Machine, price, tax and place are filled in. Red means missing.'),
      GuideStep(Icons.upload_file_rounded, 'Add the PDF and save',
          'The Sales Manager is told, and shares it with the customer.'),
    ],
  ),
  Guide(
    id: 'approve', title: 'Approve or send back',
    icon: Icons.verified_outlined, place: AppPage.approvals,
    roles: {AppRole.gmSales, AppRole.hr, AppRole.ceo},
    words: 'visit check leave lead papers yes no',
    steps: [
      GuideStep(Icons.inbox_outlined, 'Open Approvals',
          'Everything waiting for you is in one list.'),
      GuideStep(Icons.visibility_outlined, 'Read it once',
          'Tap a row to see the photo and the facts.'),
      GuideStep(Icons.thumbs_up_down_outlined, 'Decide',
          'Say yes, or send it back. The person is told at once.'),
    ],
  ),
  Guide(
    id: 'payment', title: 'Record a payment',
    icon: Icons.account_balance_wallet_outlined, place: AppPage.payments,
    roles: {AppRole.finance, AppRole.financeStaff}, words: 'money bank due overdue confirm deal',
    steps: [
      GuideStep(Icons.inbox_outlined, 'Open Payments',
          'Overdue ones are at the top.'),
      GuideStep(Icons.account_balance_outlined, 'Check the bank statement',
          'Make sure the money is there, and copy its reference.'),
      GuideStep(Icons.check_circle_outline_rounded, 'Fill in the amount and save',
          'The sales team can see it straight away.'),
    ],
  ),
  Guide(
    id: 'mark', title: 'Mark attendance',
    icon: Icons.how_to_reg_outlined, place: AppPage.attendance,
    roles: {AppRole.hr}, words: 'present absent leave holiday team save',
    steps: [
      GuideStep(Icons.how_to_reg_outlined, 'Open Attendance',
          'It opens on today. The arrows go to another day.'),
      GuideStep(Icons.done_all_rounded, 'Mark everyone present',
          'One tap marks all who are left. Then change the few who are away.'),
      GuideStep(Icons.save_outlined, 'Save',
          'Nothing counts until you save. You can correct a day later.'),
    ],
  ),
  Guide(
    id: 'lead', title: 'Add a new customer',
    icon: Icons.person_add_alt_outlined, place: AppPage.sales,
    roles: {AppRole.salesManager, AppRole.gmSales}, words: 'lead create new company gst',
    steps: [
      GuideStep(Icons.add_circle_outline_rounded, 'Tap "Add a lead"',
          'It is at the bottom of the Sales page.'),
      GuideStep(Icons.apartment_rounded, 'Say who and where',
          'You need the phone number, the GST number and the PIN code of the site.'),
      GuideStep(Icons.precision_manufacturing_outlined, 'Choose the machines',
          'Tap plus for each one, then Save. The app tells you what comes next.'),
    ],
  ),
  Guide(
    id: 'close', title: 'Finish a deal',
    icon: Icons.handshake_outlined, place: AppPage.sales,
    roles: {AppRole.salesManager}, words: 'final price bank advance finance lost won payment',
    steps: [
      GuideStep(Icons.handshake_outlined, 'Agree on the price',
          'When the customer says yes, tap "Agree final price".'),
      GuideStep(Icons.send_outlined, 'Hand it to Finance',
          'Say how they pay: through a bank, or an advance first.'),
      GuideStep(Icons.upload_file_outlined, "Add the bank's order",
          'Only when a bank pays. Your GM checks the paper.'),
    ],
  ),
  Guide(
    id: 'tender', title: 'Give out a tender',
    icon: Icons.public_rounded, place: AppPage.tenders,
    roles: {AppRole.coordinator, AppRole.gmSales}, words: 'government work builder assign',
    steps: [
      GuideStep(Icons.public_rounded, 'Open Tenders', 'It is under More.'),
      GuideStep(Icons.visibility_outlined, 'Open one',
          'Green means that this builder already bought from us.'),
      GuideStep(Icons.send_outlined, 'Choose a Sales Manager',
          'Fill in the place and tap "Give it out". It becomes a lead.'),
    ],
  ),
  Guide(
    id: 'target', title: 'Set a target',
    icon: Icons.flag_outlined, place: AppPage.team,
    roles: {AppRole.gmSales, AppRole.ceo}, words: 'month machines visits incentive team',
    steps: [
      GuideStep(Icons.groups_outlined, 'Open Team and targets', 'It is under More.'),
      GuideStep(Icons.person_outline_rounded, 'Tap a person',
          'Write how many machines and visits they should reach this month.'),
      GuideStep(Icons.redeem_outlined, 'Set the incentive',
          'Further down. It says what each machine pays.'),
    ],
  ),
  Guide(
    id: 'price', title: 'Change a price',
    icon: Icons.sell_outlined, place: AppPage.prices,
    roles: {AppRole.gmSales, AppRole.finance, AppRole.ceo}, words: 'machine gst tax product cost',
    steps: [
      GuideStep(Icons.sell_outlined, 'Open Products and prices', 'It is under More.'),
      GuideStep(Icons.precision_manufacturing_outlined, 'Tap the machine',
          'You see the price now, and every price before it.'),
      GuideStep(Icons.edit_outlined, 'Tap "Change the price"',
          'It counts from today. Old quotations stay as they were.'),
    ],
  ),
  Guide(
    id: 'paperwork', title: 'Do the paperwork',
    icon: Icons.receipt_long_outlined, place: AppPage.paperwork,
    roles: {AppRole.finance, AppRole.financeStaff}, words: 'registration invoice number rto',
    steps: [
      GuideStep(Icons.receipt_long_outlined, 'Open Paperwork', 'It is under More.'),
      GuideStep(Icons.app_registration_rounded, 'Registration first',
          'Write the registration number and save.'),
      GuideStep(Icons.description_outlined, 'Then the invoice',
          'Write the invoice number, save, and mark everything as done.'),
    ],
  ),
  Guide(
    id: 'correct', title: 'Correct a day in your attendance',
    icon: Icons.edit_calendar_outlined, place: AppPage.leave,
    roles: {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales, AppRole.finance,
      AppRole.financeStaff, AppRole.staff},
    words: 'wrong absent regularise mistake month',
    steps: [
      GuideStep(Icons.calendar_month_outlined, 'Find the day',
          'Open Attendance and leave. Each colour is explained under the month.'),
      GuideStep(Icons.touch_app_outlined, 'Tap the day',
          'Choose what it was, and write what happened.'),
      GuideStep(Icons.send_outlined, 'Send it to HR', 'You see the answer on the same page.'),
    ],
  ),
  Guide(
    id: 'papers', title: 'Send your papers to HR',
    icon: Icons.folder_shared_outlined, place: AppPage.myPapers,
    roles: {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales, AppRole.finance,
      AppRole.financeStaff, AppRole.staff},
    words: 'aadhaar pan photo marksheet upload document joining',
    steps: [
      GuideStep(Icons.folder_shared_outlined, 'Open My papers', 'It is under More.'),
      GuideStep(Icons.photo_camera_outlined, 'Tap Add',
          'Take a photo of the paper, or choose a file from the phone.'),
      GuideStep(Icons.verified_outlined, 'HR checks it',
          'If one is sent back, you see why. Add it again.'),
    ],
  ),
  Guide(
    id: 'shift', title: 'Give somebody a shift',
    icon: Icons.schedule_outlined, place: AppPage.directory,
    roles: {AppRole.hr}, words: 'time start end late rules leave days',
    steps: [
      GuideStep(Icons.tune_rounded, 'Make the shift once',
          'More, then Leave and shifts, then "Add a shift".'),
      GuideStep(Icons.badge_outlined, 'Open the person', 'In the Staff directory.'),
      GuideStep(Icons.schedule_outlined, 'Tap "Give a shift"',
          'Attendance then knows when they are late.'),
    ],
  ),
  Guide(
    id: 'give', title: 'Give somebody a task',
    icon: Icons.assignment_ind_outlined, place: AppPage.tasks,
    roles: {AppRole.salesManager, AppRole.gmSales, AppRole.finance, AppRole.hr, AppRole.ceo},
    words: 'assign work new add team',
    steps: [
      GuideStep(Icons.add_task_rounded, 'Tap "New task"', 'It is at the bottom of Tasks.'),
      GuideStep(Icons.person_outline_rounded, 'Choose the person',
          'And the day it must be done.'),
      GuideStep(Icons.verified_outlined, 'Check it when it is done',
          'It comes to you. Say yes, or send it back.'),
    ],
  ),
  Guide(
    id: 'person', title: 'Add a person to the app',
    icon: Icons.person_add_alt_1_outlined, place: AppPage.logins,
    roles: {AppRole.admin, AppRole.ceo}, words: 'login user staff invite new join email',
    steps: [
      GuideStep(Icons.person_add_alt_1_outlined, 'Tap "Add a person"',
          'Write their name, employee ID, work email and mobile number.'),
      GuideStep(Icons.badge_outlined, 'Choose the job role',
          'It decides what they see in the app.'),
      GuideStep(Icons.forward_to_inbox_outlined, 'They get an email',
          'They sign in with it. If it is lost, open the person and send it again.'),
    ],
  ),
  Guide(
    id: 'place', title: 'Add a dealership',
    icon: Icons.storefront_outlined, place: AppPage.places,
    roles: {AppRole.admin, AppRole.ceo}, words: 'unit branch department office new',
    steps: [
      GuideStep(Icons.add_business_outlined, 'Tap "Add a dealership"', 'Write its name.'),
      GuideStep(Icons.groups_outlined, 'Choose its departments', 'Such as Sales, Service and Parts.'),
      GuideStep(Icons.manage_accounts_outlined, 'Put people in it',
          'Open a person in Staff and logins, then change where they work.'),
    ],
  ),
  Guide(
    id: 'stop', title: 'Stop a login',
    icon: Icons.block_rounded, place: AppPage.logins,
    roles: {AppRole.admin, AppRole.ceo}, words: 'leave left resign deactivate remove lost phone',
    steps: [
      GuideStep(Icons.search_rounded, 'Find the person', 'In Staff and logins.'),
      GuideStep(Icons.block_rounded, 'Tap "Stop this login"', 'They cannot sign in any more.'),
      GuideStep(Icons.inventory_2_outlined, 'Their work stays',
          'Leads, visits and tasks are not deleted. You can start the login again.'),
    ],
  ),
  Guide(
    id: 'list', title: 'Add many from Excel',
    icon: Icons.upload_file_outlined, place: AppPage.lists,
    roles: {AppRole.coordinator, AppRole.gmSales, AppRole.ceo},
    words: 'import upload sheet tender customer csv bulk',
    steps: [
      GuideStep(Icons.upload_file_outlined, 'Choose the kind of list', 'More, then Excel lists.'),
      GuideStep(Icons.fact_check_outlined, 'Check the lines',
          'Wrong ones are marked. Tap one to correct it.'),
      GuideStep(Icons.check_rounded, 'Save the good ones', 'Nothing is added before that.'),
    ],
  ),
  Guide(
    id: 'ask', title: 'Ask by typing or speaking',
    icon: Icons.auto_awesome_outlined, place: AppPage.assistant,
    words: 'voice speak assistant ai question chat mic',
    steps: [
      GuideStep(Icons.auto_awesome_outlined, 'Open Ask APEPS', 'It is under More.'),
      GuideStep(Icons.mic_none_rounded, 'Type, or tap the microphone',
          'Read what it heard, then send it.'),
      GuideStep(Icons.thumb_up_alt_outlined, 'You decide',
          'It never changes anything before you say yes.'),
    ],
  ),
];

List<Guide> guidesFor(AppRole role) =>
    guides.where((g) => g.roles?.contains(role) ?? true).toList();
