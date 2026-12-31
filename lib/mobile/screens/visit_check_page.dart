import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../lead_widgets.dart';
import '../pictures.dart';
import '../roles.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Checks visits one after another, so ten take a minute.
class VisitCheckPage extends StatefulWidget {
  const VisitCheckPage(this.first, {super.key});
  final WorkItem first;
  @override
  State<VisitCheckPage> createState() => _VisitCheckPageState();
}

class _VisitCheckPageState extends State<VisitCheckPage> {
  final _scroll = ScrollController();
  late WorkItem _item = widget.first;
  int _checked = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _decide(bool yes, String result, [String reason = '']) async {
    final model = SampleScope.of(context);
    if (!await saved(context, model.decide(_item, yes, result, reason)) || !mounted) {
      return;
    }
    _checked++;
    final next = model.openWork.where((w) => w.job is VisitProof).firstOrNull;
    if (next == null) {
      final page = Navigator.of(context)..pop();
      return showNote(page.context,
          _checked == 1 ? '${_item.title}: ${result.toLowerCase()}' : 'All visits are checked');
    }
    _scroll.jumpTo(0);
    setState(() => _item = next);
  }

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final proof = _item.job! as VisitProof;
    final left = model.openWork.where((w) => w.job is VisitProof).length;
    final hr = model.role == AppRole.hr;
    final first = proof.by.split(' ').first;
    return JobPage(
      title: 'Check the visit',
      note: '${_checked + 1} of ${_checked + left}',
      scroll: _scroll,
      actions: [
        PrimaryButton(hr ? 'Approve this visit' : 'Yes, verify this visit',
            icon: Icons.check_rounded,
            onPressed: () => _decide(true, hr ? 'Approved' : 'Verified, now with HR')),
        OutlinedButton(
            onPressed: () async {
              final reason = await askReason(context,
                  title: 'Send it back to $first',
                  text: 'It will not count until they fix it.',
                  button: 'Send it back',
                  reasons: const [
                    'The photo was not clear',
                    'Wrong place',
                    'Details are missing',
                  ]);
              if (reason != null && mounted) _decide(false, 'Sent back', reason);
            },
            child: const Text('Send it back')),
      ],
      children: [
        Row(children: [
          Monogram(_item.title, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_item.title, style: AppText.section),
              Text(_item.text, style: AppText.meta),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        if (proof.flag != null)
          Notice(Icons.wrong_location_outlined, proof.flag!, tone: Tone.red),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(children: [
            ProofPhoto(proof, height: 220),
            Positioned(
              left: 0, right: 0, bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
                color: const Color(0xB30D2337),
                child: Row(children: [
                  const Icon(Icons.place_rounded, size: 17, color: Colors.white),
                  const SizedBox(width: 7),
                  Expanded(
                      child: Text(proof.stamp,
                          style: AppText.meta.copyWith(color: Colors.white))),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        RowGroup(children: [
          for (final (name, value) in _item.facts)
            if (name != 'Customer')
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: FactRow(name, value)),
          if (proof.remark != null)
            Padding(
                padding: const EdgeInsets.all(14),
                child: Text('"${proof.remark}"', style: AppText.body)),
        ]),
      ],
    );
  }
}
