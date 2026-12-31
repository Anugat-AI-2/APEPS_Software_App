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
    icon: Icons.beach_access_outlined, place: AppPage.home,
    roles: {AppRole.salesManager, AppRole.coordinator, AppRole.gmSales, AppRole.finance},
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
    roles: {AppRole.finance}, words: 'money bank due overdue confirm deal',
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
];

List<Guide> guidesFor(AppRole role) =>
    guides.where((g) => g.roles?.contains(role) ?? true).toList();
