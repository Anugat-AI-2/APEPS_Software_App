import 'package:flutter/material.dart';

/// Where "Take me there" goes at the end of a guide.
enum GuidePlace { home, sales, tasks, calendar }

class GuideStep {
  const GuideStep(this.icon, this.title, this.text);
  final IconData icon;
  final String title, text;
}

class Guide {
  const Guide({
    required this.id,
    required this.title,
    required this.minutes,
    required this.icon,
    required this.place,
    required this.steps,
    this.words = '',
  });
  final String id, title, minutes;
  final IconData icon;
  final GuidePlace place;
  final List<GuideStep> steps;

  /// Extra words a person might type when looking for this.
  final String words;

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
    id: 'attendance', title: 'Mark your attendance', minutes: '3 steps',
    icon: Icons.how_to_reg_outlined, place: GuidePlace.home,
    words: 'check in present office time day start punch',
    steps: [
      GuideStep(Icons.home_outlined, 'Open Home',
          'Attendance is the first card on your Home screen.'),
      GuideStep(Icons.touch_app_outlined, 'Tap "I am here"',
          'The app notes the time and the place for you.'),
      GuideStep(Icons.check_circle_outline_rounded, 'See the green tick',
          'It shows the time you came in. You are done for the day.'),
    ],
  ),
  Guide(
    id: 'book', title: 'Book a visit', minutes: '3 steps',
    icon: Icons.event_available_outlined, place: GuidePlace.sales,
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
    id: 'log', title: 'Log a visit so it counts', minutes: '4 steps',
    icon: Icons.photo_camera_outlined, place: GuidePlace.home,
    words: 'photo proof report site place location sent back',
    steps: [
      GuideStep(Icons.place_outlined, 'Do it at the site',
          'The app adds the place by itself, so log the visit before you leave.'),
      GuideStep(Icons.photo_camera_outlined, 'Take one clear photo',
          'Show the site or the machine. A dark or blurred photo is sent back.'),
      GuideStep(Icons.edit_note_rounded, 'Say how it went',
          'Tap one answer. Add a line if there is more to say.'),
      GuideStep(Icons.verified_outlined, 'Your GM checks it',
          'Then HR approves it, and the visit counts for your month.'),
    ],
  ),
  Guide(
    id: 'quote', title: 'Share a quotation', minutes: '3 steps',
    icon: Icons.request_quote_outlined, place: GuidePlace.sales,
    words: 'price pdf whatsapp send customer rate',
    steps: [
      GuideStep(Icons.notifications_none_rounded, 'Wait for "Quotation ready"',
          'It shows on Home under "Needs you".'),
      GuideStep(Icons.visibility_outlined, 'Check the machine and price',
          'Open the customer and read it once before you send it.'),
      GuideStep(Icons.share_outlined, 'Tap "Share quotation"',
          'Send it on WhatsApp. The app keeps a note that you shared it.'),
    ],
  ),
  Guide(
    id: 'task', title: 'Finish a task', minutes: '2 steps',
    icon: Icons.task_alt_rounded, place: GuidePlace.tasks,
    words: 'complete done work todo late',
    steps: [
      GuideStep(Icons.checklist_rounded, 'Open Tasks',
          'Late work is at the top, then today, then later.'),
      GuideStep(Icons.radio_button_unchecked_rounded, 'Tap the circle',
          'The person who gave you the task can see it is done. '
          'Tapped by mistake? Tap Undo.'),
    ],
  ),
];
