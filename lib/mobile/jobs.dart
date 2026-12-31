import 'roles.dart';

/// The things people fill in or check: quotations, deals, attendance, papers.

/// 3700000 as ₹37,00,000.
String rupees(num amount) => '₹${groupDigits('${amount.round()}')}';

/// Commas the Indian way: the last three digits, then pairs.
String groupDigits(String digits) {
  if (digits.length <= 3) return digits;
  final head = digits.substring(0, digits.length - 3);
  final pairs = head.replaceAllMapped(
      RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '$pairs,${digits.substring(digits.length - 3)}';
}

/// 3700000 as ₹37 lakh, for reading at a glance.
String shortRupees(num amount) {
  String trim(double v) =>
      v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  if (amount >= 1e7) return '₹${(amount / 1e7).toStringAsFixed(2)} Cr';
  if (amount >= 1e5) return '₹${trim(amount / 1e5)} lakh';
  return rupees(amount);
}

/// Made-up price list.
const machinePrices = {
  'Self-loading mixer': 3700000,
  'Excavator': 6200000,
  'Drill rig': 18500000,
  'Crusher plant': 24000000,
};

class QuoteLine {
  QuoteLine(this.model, this.count, this.price);
  final String model;
  int count;

  /// For one machine, before tax. Null until someone fills it in.
  int? price;
}

enum QuoteStatus {
  asked('To prepare'),
  ready('Ready to share'),
  shared('Shared');

  const QuoteStatus(this.label);
  final String label;
}

const sampleGstin = '22AAAAA0000A1Z5', samplePan = 'AAAAA0000A';

class Quote {
  Quote({
    required this.customer,
    required this.askedBy,
    required this.asked,
    required this.lines,
    required this.site,
    this.gstin = sampleGstin,
    this.pan = samplePan,
    this.late = false,
    this.note = '',
    this.status = QuoteStatus.asked,
  });
  final String customer, askedBy, asked;
  final bool late;
  List<QuoteLine> lines;
  String site, gstin, pan, note, rto = 'Raipur', extras = '';
  double gst = 18, tcs = 1;

  /// Somebody chose [gst] already. If not, the company's own rate is used.
  bool gstChosen = false;

  /// Null when insurance is already in the price.
  int? insurance;
  bool registeredByUs = true;
  QuoteStatus status;

  num get subtotal => lines.fold(0, (sum, l) => sum + l.count * (l.price ?? 0));
  num get gstAmount => subtotal * gst / 100;

  /// Charged on the amount after GST.
  num get tcsAmount => (subtotal + gstAmount) * tcs / 100;
  num get total => subtotal + gstAmount + tcsAmount;

  String get machines => machineText(lines);
}

/// "2 excavators, 1 drill rig". Brand names keep their capitals.
String machineText(List<QuoteLine> lines) => lines.map((l) {
      final brand = l.model.contains(RegExp(r' [A-Z]'));
      final name = brand ? l.model : l.model.toLowerCase();
      return '${l.count} $name${l.count > 1 ? 's' : ''}';
    }).join(', ');

/// How much of it, from 0 to 1. Nothing out of nothing is 0.
double share(num part, num whole) => whole == 0 ? 0 : part / whole;

/// Why a deal is with Finance.
enum DealStep { advance, bank, sign, due }

class Deal {
  Deal({
    required this.customer,
    required this.machine,
    required this.dealership,
    required this.by,
    required this.price,
    required this.step,
    this.received = 0,
    this.expected = 0,
    this.dueText = '',
  });
  final String customer, machine, dealership, by, dueText;
  final int price;
  final DealStep step;

  /// What should arrive now.
  final int expected;
  int received;

  /// What Finance is recording now, and where to find it at the bank.
  int arrived = 0;
  String reference = '';
  int get left => price - received;
}

/// How a visit was proved.
class VisitProof {
  const VisitProof({required this.by, required this.stamp, this.remark, this.flag,
      this.photoKey});

  /// Where the server keeps the photo.
  final String? photoKey;

  /// The place and time the app wrote on the photo.
  final String by, stamp;
  final String? remark;

  /// Set when the app thinks something is wrong.
  final String? flag;
}

class JoiningPapers {
  JoiningPapers(this.person, this.job, this.papers);

  /// Empty is a yes; anything else is why it goes back.
  Map<String, String> said = {};
  final String person, job;
  final List<String> papers;
}

/// What HR can mark. The same seven as on the website.
enum DayMark {
  present('Present'),
  holiday('Holiday'),
  casual('Casual leave'),
  sick('Sick leave'),
  earned('Earned leave'),
  compOff('Comp off'),
  unpaid('Leave without pay');

  const DayMark(this.label);
  final String label;
}

class Staff {
  const Staff(this.name, this.job, this.place, [this.id]);
  final String name, job, place;
  final String? id;

  /// Two people can have the same name.
  String get key => id ?? name;
}

const staff = [
  Staff('Rajat Sharma', 'Sales Manager', 'Raipur'),
  Staff('Pooja Sahu', 'Sales Coordinator', 'Raipur'),
  Staff('Meera Iyer', 'GM - Sales', 'Raipur'),
  Staff('Vikram Jain', 'Finance Manager', 'Raipur'),
  Staff('Rohit Verma', 'Finance Executive', 'Raipur'),
  Staff('Deepak Nishad', 'Service engineer', 'Raipur'),
  Staff('Farah Ali', 'Sales Manager', 'Bilaspur'),
  Staff('Kiran Yadav', 'Store keeper', 'Bilaspur'),
  Staff('Geeta Nag', 'Finance Executive', 'Bilaspur'),
  Staff('Sunil Dewangan', 'Sales Manager', 'Bhilai'),
  Staff('Lakshmi Kurre', 'Service engineer', 'Bhilai'),
  Staff('Manoj Baghel', 'Driver', 'Bhilai'),
];

/// Who is marked before HR opens the page this morning.
const markedEarly = {
  'Rajat Sharma': DayMark.present,
  'Pooja Sahu': DayMark.present,
  'Meera Iyer': DayMark.present,
  'Vikram Jain': DayMark.present,
  'Rohit Verma': DayMark.casual,
  'Kiran Yadav': DayMark.sick,
};

/// Company numbers for one stretch of time.
class Period {
  const Period(this.label, this.winRate, this.open, this.wonCr, this.visits,
      this.leadsAtStage, this.heat, this.places, this.people,
      [this.stageNames]);
  final String label;
  final int winRate, open, visits;
  final double wonCr;

  /// How many leads came at least this far, in the order of the stages.
  final List<int> leadsAtStage;

  /// The server's own names for them. Null uses the four stages.
  final List<String>? stageNames;

  /// Hot, warm, cold.
  final List<int> heat;

  /// Dealership, won in Cr, orders won, open leads, open value in Cr.
  final List<(String, double, int, int, double)> places;

  /// Person, orders won, leads, visits.
  final List<(String, int, int, int)> people;
}

const periods = [
  Period('This month', 25, 48, 9.2, 131, [64, 41, 24, 16], [14, 21, 13], [
    ('Raipur', 4.1, 7, 20, 12.6),
    ('Bilaspur', 3.0, 5, 16, 8.4),
    ('Bhilai', 2.1, 4, 12, 6.9),
  ], [
    ('Farah Ali', 7, 22, 57),
    ('Rajat Sharma', 6, 24, 48),
    ('Sunil Dewangan', 3, 18, 26),
  ]),
  Period('This quarter', 28, 61, 26.8, 402, [161, 108, 69, 45], [19, 26, 16], [
    ('Raipur', 11.9, 20, 26, 15.1),
    ('Bilaspur', 9.3, 15, 20, 10.2),
    ('Bhilai', 5.6, 10, 15, 8.0),
  ], [
    ('Farah Ali', 19, 56, 168),
    ('Rajat Sharma', 17, 60, 149),
    ('Sunil Dewangan', 9, 45, 85),
  ]),
  Period('This year', 27, 61, 88.4, 1486, [602, 397, 241, 163], [19, 26, 16], [
    ('Raipur', 39.2, 71, 26, 15.1),
    ('Bilaspur', 30.6, 56, 20, 10.2),
    ('Bhilai', 18.6, 36, 15, 8.0),
  ], [
    ('Farah Ali', 68, 214, 610),
    ('Rajat Sharma', 61, 221, 547),
    ('Sunil Dewangan', 34, 167, 329),
  ]),
];

/// Used where a row on Home leads to a whole page.
class GoTo {
  const GoTo(this.page);
  final AppPage page;
}
