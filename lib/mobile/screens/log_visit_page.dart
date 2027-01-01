import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../job_widgets.dart';
import '../kit.dart';
import '../lead_widgets.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Step { photo, answer, details, check, sent }

/// Photo, one answer, a few details, check, send. One question on the screen at a time.
class LogVisitPage extends StatefulWidget {
  const LogVisitPage({super.key, required this.lead});
  final Lead lead;
  @override
  State<LogVisitPage> createState() => _LogVisitPageState();
}

class _LogVisitPageState extends State<LogVisitPage> {
  static const _answers = [
    (Icons.request_quote_outlined, 'Wants a quotation'),
    (Icons.thumb_up_alt_outlined, 'Interested, call again later'),
    (Icons.groups_outlined, 'Has to ask someone else'),
    (Icons.do_not_disturb_alt_rounded, 'Not interested'),
  ];
  final _note = TextEditingController();
  _Step _step = _Step.photo;
  String? _photoTime;
  int? _answer;

  // The website's visit report.
  static const _interests = [
    ('Hot', 'Ready to buy'),
    ('Warm', 'Interested, not ready'),
    ('Cold', 'Not now'),
  ];
  late final _met = TextEditingController(text: metBefore(widget.lead)),
      _phone = TextEditingController(text: widget.lead.phone),
      _site = TextEditingController(text: widget.lead.place);
  late final _wishes = Wishes([for (final l in widget.lead.wants) (l.model, l.count, l.price)]);
  VisitPhoto? _photoTaken;
  bool _sending = false;
  int? _interest;
  DateTime? _nextVisit;

  List<(String, String)> get _report => [
        ('Met', _met.text.trim()),
        if (_phone.text.trim().isNotEmpty) ('Phone', _phone.text.trim()),
        ('Place', _site.text.trim()),
        ('Time', 'Today, $_photoTime'),
        ('Result', _answers[_answer!].$2),
        if (_wishes.counts.isNotEmpty)
          ('Machines', [
            for (final w in _wishes.all.entries) Wishes.say(w.key, w.value),
          ].join(', ')),
        ('Interest', _interests[_interest!].$1),
        ('Next visit', _nextVisit == null ? 'Not planned' : shortDate(_nextVisit!)),
        if (_note.text.trim().isNotEmpty) ('Note', _note.text.trim()),
      ];

  Lead get lead => SampleScope.of(context).leadNow(widget.lead);

  @override
  void dispose() {
    for (final c in [_note, _met, _phone, _site]) {
      c.dispose();
    }
    _wishes.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final photo = await SampleScope.of(context).takePhoto();
      if (photo == null || !mounted) return;
      final now = nowInIndia();
      setState(() {
        _photoTaken = photo;
        _photoTime = clock(now.hour, now.minute);
      });
    } on String catch (why) {
      if (mounted) showNote(context, why);
    }
  }

  Future<void> _back() async {
    if (_step.index > 0 && _step != _Step.sent) {
      return setState(() => _step = _Step.values[_step.index - 1]);
    }
    if (_step == _Step.photo && _photoTime != null) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Leave without sending?', style: AppText.section),
          content: const Text('Your photo will not be kept.', style: AppText.body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Leave')),
            FilledButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Stay')),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _send() async {
    if (_sending) return;
    _sending = true;
    final ok = await saved(
        context,
        SampleScope.of(context).visitLogged(
            lead,
            VisitReport(
                photo: _photoTaken!,
                met: _met.text.trim(),
                result: _answers[_answer!].$2,
                interest: _interests[_interest!].$1.toLowerCase(),
                machines: {..._wishes.counts.keys},
                wishes: _wishes.all,
                phone: _phone.text.trim(),
                site: _site.text.trim(),
                note: _note.text.trim(),
                nextVisit: _nextVisit),
            wantsQuotation: _answer == 0,
            report: _report));
    _sending = false;
    if (ok && mounted) setState(() => _step = _Step.sent);
  }

  @override
  Widget build(BuildContext context) {
    final sent = _step == _Step.sent;
    return PopScope(
      canPop: sent || (_step == _Step.photo && _photoTime == null),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: sent
            ? null
            : AppBar(
                backgroundColor: AppColors.canvas,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                    tooltip: 'Back',
                    onPressed: _back,
                    icon: const Icon(Icons.arrow_back_rounded)),
                titleSpacing: 0,
                title: Text(lead.customer, style: AppText.section),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Text('Step ${_step.index + 1} of 4',
                        style: AppText.meta)),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ProgressLine(
                        value: (_step.index + 1) / 4, color: AppColors.amber)),
                ),
              ),
        body: PageBackground(
          child: SafeArea(
            child: Column(children: [
              Expanded(
                child: ListView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                  children: switch (_step) {
                    _Step.photo => _photo(),
                    _Step.answer => _howDidItGo(),
                    _Step.details => _details(),
                    _Step.check => _checkIt(),
                    _Step.sent => _sent(),
                  }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buttons()),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _buttons() => switch (_step) {
        _Step.photo when _photoTime == null => [
            PrimaryButton('Take photo',
                icon: Icons.photo_camera_rounded,
                amber: true,
                onPressed: _takePhoto),
          ],
        _Step.photo => [
            PrimaryButton('Use this photo',
                icon: Icons.check_rounded,
                onPressed: () => setState(() => _step = _Step.answer)),
            const SizedBox(height: 4),
            TextButton(
                onPressed: _takePhoto, child: const Text('Take it again')),
          ],
        _Step.answer => [
            PrimaryButton(_answer == null ? 'Choose one answer' : 'Next',
                onPressed: _answer == null
                    ? null
                    : () => setState(() => _step = _Step.details)),
          ],
        _Step.details => [
            PrimaryButton(
                _interest == null
                    ? 'Choose how interested'
                    : _met.text.trim().isEmpty
                        ? 'Write who you met'
                        : _site.text.trim().isEmpty ? 'Write which site' : 'Next',
                onPressed: _interest == null || _met.text.trim().isEmpty ||
                        _site.text.trim().isEmpty
                    ? null
                    : () => setState(() => _step = _Step.check)),
          ],
        _Step.check => [
            PrimaryButton('Send to my GM',
                icon: Icons.send_rounded, onPressed: _send),
          ],
        _Step.sent => [
            if (_answer == 0 && lead.need == LeadNeed.askQuotation) ...[
              PrimaryButton('Ask for the quotation',
                  icon: Icons.request_quote_outlined,
                  amber: true,
                  onPressed: () {
                    final page = Navigator.of(context);
                    page.pop();
                    showAskQuotation(page.context, lead);
                  }),
              const SizedBox(height: 8),
            ],
            PrimaryButton('Done', onPressed: () => Navigator.of(context).pop()),
          ],
      };

  List<Widget> _photo() {
    final time = _photoTime;
    return [
      if (lead.need == LeadNeed.redoVisit && time == null) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.redSoft, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Icon(Icons.replay_rounded, color: AppColors.red),
            const SizedBox(width: 12),
            Expanded(
                child: Text(lead.next,
                    style: AppText.body.copyWith(color: AppColors.ink))),
          ]),
        ),
        const SizedBox(height: 20),
      ],
      Text(time == null ? 'Take one clear photo' : 'Is the photo clear?',
          style: AppText.pageTitle),
      const SizedBox(height: 6),
      Text(
          time == null
              ? 'Show the site or the machine.'
              : 'You should be able to see the site or the machine.',
          style: AppText.body),
      const SizedBox(height: 20),
      if (time == null)
        Material(
          color: AppColors.night,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _takePhoto,
            child: const CustomPaint(
              painter: _FramePainter(),
              child: SizedBox(
                height: 280,
                child: Icon(Icons.photo_camera_rounded,
                    color: AppColors.amber, size: 60)),
            ),
          ),
        )
      else
        TakenPhoto(_photoTaken!, height: 280),
      const SizedBox(height: 14),
      Row(children: [
        const Icon(Icons.place_outlined, size: 20, color: AppColors.inkMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              time == null
                  ? 'The app adds the time and place for you.'
                  : '${lead.place}, $time',
              style: AppText.body)),
      ]),
    ];
  }

  List<Widget> _howDidItGo() => [
        const Text('How did it go?', style: AppText.pageTitle),
        const SizedBox(height: 20),
        RowGroup(indent: 52, children: [
          for (final (i, a) in _answers.indexed)
            Semantics(
              button: true,
              selected: _answer == i,
              child: Ink(
                color: _answer == i ? AppColors.blueSoft : null,
                child: InkWell(
                  onTap: () => setState(() => _answer = i),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(a.$1, size: 23, color: AppColors.black),
                      const SizedBox(width: 14),
                      Expanded(child: Text(a.$2, style: AppText.row)),
                      Icon(
                          _answer == i
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: _answer == i
                              ? AppColors.blue
                              : const Color(0xFF9AA5B5)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        const Text('Anything else? You can leave this empty.',
            style: AppText.body),
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.body.copyWith(color: AppColors.ink),
          decoration:
              const InputDecoration(hintText: 'Example: needs delivery by March')),
      ];

  List<Widget> _details() {
    Widget title(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 9),
        child: Text(text, style: AppText.title));
    return [
      const Text('A few details', style: AppText.pageTitle),
      title('How interested are they?'),
      Row(children: [
        for (final (i, t) in _interests.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: ChoicePill(t.$1,
                selected: _interest == i,
                onTap: () => setState(() => _interest = i))),
        ],
      ]),
      if (_interest != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(_interests[_interest!].$2, style: AppText.meta)),
      title('Who did you meet?'),
      LabelField('Name', _met, onChanged: () => setState(() {})),
      LabelField('Phone number (optional)', _phone, number: true),
      LabelField('Which site?', _site, onChanged: () => setState(() {})),
      const Text('Machines they want', style: AppText.title),
      const SizedBox(height: 9),
      WishesField(_wishes, onChanged: () => setState(() {})),
      title('Next visit'),
      NextVisitPills(_nextVisit, onChanged: (d) => setState(() => _nextVisit = d)),
    ];
  }

  List<Widget> _checkIt() => [
        const Text('Check and send', style: AppText.pageTitle),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TakenPhoto(_photoTaken!, height: 170),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(children: [
                FactRow('Customer', lead.customer),
                for (final (name, value) in _report) FactRow(name, value),
              ]),
            ),
          ]),
        ),
      ];

  List<Widget> _sent() {
    Widget row(IconData icon, Tone tone, String title, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            IconTile(icon, tone: tone),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.title),
                  Text(text, style: AppText.meta),
                ]),
            ),
          ]),
        );
    return [
      const SizedBox(height: 28),
      const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 88),
      const SizedBox(height: 16),
      const Text('Visit sent',
          style: AppText.pageTitle, textAlign: TextAlign.center),
      const SizedBox(height: 4),
      Text('${lead.customer} is up to date.',
          style: AppText.body, textAlign: TextAlign.center),
      const SizedBox(height: 28),
      AppCard(
        child: Column(children: [
          row(Icons.check_rounded, Tone.green, 'You logged the visit',
              'Today, $_photoTime'),
          row(Icons.visibility_outlined, Tone.amber, 'Your GM checks it',
              'We tell you if it is sent back'),
          row(Icons.verified_outlined, Tone.grey, 'HR approves it',
              'Then it counts for your month'),
        ]),
      ),
    ];
  }
}

/// Corner marks, so the box reads as a camera.
class _FramePainter extends CustomPainter {
  const _FramePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final r = (Offset.zero & size).deflate(28);
    for (final (c, x, y) in [
      (r.topLeft, 1, 1),
      (r.topRight, -1, 1),
      (r.bottomLeft, 1, -1),
      (r.bottomRight, -1, -1),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + 32 * x, c.dy)
          ..lineTo(c.dx, c.dy)
          ..lineTo(c.dx, c.dy + 32 * y),
        p);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => false;
}

/// The name on the lead, unless nobody has written one down yet.
String metBefore(Lead lead) => lead.contact == noContact ? '' : lead.contact;

/// Soon, or any other day.
class NextVisitPills extends StatelessWidget {
  const NextVisitPills(this.day, {super.key, required this.onChanged});
  final DateTime? day;
  final ValueChanged<DateTime?> onChanged;
  @override
  Widget build(BuildContext context) {
    final soon = [
      ('Not planned', null),
      ('In 3 days', SampleModel.inDays(3)),
      ('In 1 week', SampleModel.inDays(7)),
      ('In 2 weeks', SampleModel.inDays(14)),
    ];
    final other = soon.every((s) => s.$2 != day);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final (name, d) in soon)
        ChoicePill(name, selected: day == d, onTap: () => onChanged(d)),
      ChoicePill(other ? shortDate(day!) : 'Another day', opens: true, selected: other,
          onTap: () async {
        final d = await pickDay(context, now: day);
        if (d != null) onChanged(d);
      }),
    ]);
  }
}

/// Puts a visit's report right, until the GM has checked it.
class VisitReportPage extends StatefulWidget {
  const VisitReportPage(this.lead, this.report, {super.key});
  final Lead lead;
  final Json report;
  @override
  State<VisitReportPage> createState() => _VisitReportPageState();
}

class _VisitReportPageState extends State<VisitReportPage> {
  late final Json r = widget.report;
  late final _met = TextEditingController(text: textOf(r['personMet'])),
      _said = TextEditingController(text: textOf(r['remarks']));
  late final _wishes = Wishes([
    for (final w in rowsOf(r['machines'])) ('${w['name']}', 1, w['price'] as int?),
  ]);
  late DateTime? _next = r['nextVisitDate'] == null ? null : dayOf(r['nextVisitDate']);
  String? _interest;

  @override
  void dispose() {
    _met.dispose();
    _said.dispose();
    _wishes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return JobPage(
      title: 'Correct the report',
      actions: [
        PrimaryButton('Save the report', icon: Icons.check_rounded,
            onPressed: _met.text.trim().isEmpty
                ? null
                : () => send(context, close: true, done: 'Report saved. Your GM will check it',
                    (s) => s.post('/sales/visits/${Uri.encodeComponent('${r['id']}')}/report', {
                          'personMet': _met.text.trim(),
                          'remarks': _said.text.trim(),
                          'nextVisitDate': _next == null ? null : isoDay(_next!),
                          'temperature': _interest?.toLowerCase(),
                          ...model.machinesSaid(_wishes.all),
                        }))),
      ],
      children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text(widget.lead.customer, style: AppText.pageTitle)),
        LabelField('Who did you meet?', _met, onChanged: () => setState(() {})),
        LabelField('What was said?', _said, lines: 3),
        const GroupTitle('How interested are they?'),
        PillRow(const ['Hot', 'Warm', 'Cold'], selected: _interest ?? '',
            onTap: (t) => setState(() => _interest = t)),
        const GroupTitle('Machines they want'),
        WishesField(_wishes, onChanged: () => setState(() {})),
        const GroupTitle('Next visit'),
        NextVisitPills(_next, onChanged: (d) => setState(() => _next = d)),
      ],
    );
  }
}
