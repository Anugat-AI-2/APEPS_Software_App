import 'package:flutter/material.dart';

import '../components.dart';
import '../dates.dart';
import '../lead_widgets.dart';
import '../pictures.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Step { photo, answer, check, sent }

/// Photo, one answer, check, send. One question on the screen at a time.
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

  Lead get lead => widget.lead;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _takePhoto() {
    final now = nowInIndia();
    setState(() => _photoTime = clock(now.hour, now.minute));
  }

  Future<void> _back() async {
    if (_step == _Step.answer || _step == _Step.check) {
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

  void _send() {
    SampleScope.of(context).visitLogged(lead);
    setState(() => _step = _Step.sent);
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
                backgroundColor: AppColors.pageTop,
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
                    child: Text('Step ${_step.index + 1} of 3',
                        style: AppText.meta)),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ProgressLine(
                        value: (_step.index + 1) / 3, color: AppColors.amber)),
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
                    : () => setState(() => _step = _Step.check)),
          ],
        _Step.check => [
            PrimaryButton('Send to my GM',
                icon: Icons.send_rounded, onPressed: _send),
          ],
        _Step.sent => [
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
          style: AppText.display),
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
                height: 320,
                child: Icon(Icons.photo_camera_rounded,
                    color: AppColors.amber, size: 60)),
            ),
          ),
        )
      else
        const SitePhoto(height: 320),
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
        const Text('How did it go?', style: AppText.display),
        const SizedBox(height: 20),
        for (final (i, a) in _answers.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              button: true,
              selected: _answer == i,
              child: Material(
                color: _answer == i ? AppColors.blueSoft : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                      color: _answer == i ? AppColors.blue : AppColors.line,
                      width: 2)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _answer = i),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      Icon(a.$1, color: AppColors.navy),
                      const SizedBox(width: 14),
                      Expanded(child: Text(a.$2, style: AppText.title)),
                      Icon(
                          _answer == i
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: _answer == i
                              ? AppColors.blue
                              : const Color(0xFFB4BDCA)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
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

  List<Widget> _checkIt() => [
        const Text('Check and send', style: AppText.display),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SitePhoto(height: 170),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(children: [
                FactRow('Customer', lead.customer),
                FactRow('Place', lead.place),
                FactRow('Time', 'Today, $_photoTime'),
                FactRow('Result', _answers[_answer!].$2),
                if (_note.text.trim().isNotEmpty)
                  FactRow('Note', _note.text.trim()),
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
          style: AppText.display, textAlign: TextAlign.center),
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
