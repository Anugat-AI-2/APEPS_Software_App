const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];

/// The current time in India, whatever the phone is set to.
DateTime nowInIndia() =>
    DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

String greetingFor(DateTime d) => switch (d.hour) {
      >= 4 && < 12 => 'Good morning',
      >= 12 && < 17 => 'Good afternoon',
      _ => 'Good evening',
    };

String longDate(DateTime d) =>
    '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
String shortDay(DateTime d) => _days[d.weekday - 1].substring(0, 3);
String shortDate(DateTime d) =>
    '${shortDay(d)}, ${d.day} ${_months[d.month - 1].substring(0, 3)}';

String clock(int hour, int minute) {
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'am' : 'pm'}';
}
