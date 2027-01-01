import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// A new person's papers. Each gets its own yes or no.
class PapersPage extends StatefulWidget {
  const PapersPage(this.item, {super.key});
  final WorkItem item;
  @override
  State<PapersPage> createState() => _PapersPageState();
}

class _PapersPageState extends State<PapersPage> {
  /// Empty is a yes; anything else is why it goes back.
  final Map<String, String> _said = {};

  Future<void> _reject(String paper) async {
    final reason = await askReason(context,
        title: 'What is wrong with it?',
        text: 'They will be asked to add the $paper again.',
        button: 'Send it back',
        reasons: const ['Not clear', 'Wrong paper', 'Out of date', 'Name does not match']);
    if (reason != null && mounted) setState(() => _said[paper] = reason);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.item.job! as JoiningPapers;
    final left = p.papers.length - _said.length;
    final back = _said.values.where((r) => r.isNotEmpty).length;
    return JobPage(
      title: 'Joining papers',
      note: '${_said.length} of ${p.papers.length}',
      actions: [
        PrimaryButton(
            left > 0
                ? '$left still to check'
                : back == 0
                    ? 'Finish, all papers are fine'
                    : 'Finish, send $back back',
            icon: left > 0 ? null : Icons.check_rounded,
            onPressed: left > 0
                ? null
                : () async {
                    final result = back == 0 ? 'All papers approved' : '$back sent back';
                    p.said = _said;
                    final save = SampleScope.of(context)
                        .decide(widget.item, back == 0, result);
                    if (!await saved(context, save) || !mounted) return;
                    final page = Navigator.of(this.context)..pop();
                    showNote(page.context, '${p.person}: ${result.toLowerCase()}');
                  }),
      ],
      children: [
        Row(children: [
          Monogram(p.person, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.person, style: AppText.section),
              Text(p.job, style: AppText.meta),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        RowGroup(indent: 66, children: [
          for (final paper in p.papers) _row(paper, _said[paper]),
        ]),
        const SizedBox(height: 12),
        const Text('Tap a paper to open it. Then say yes or no.',
            textAlign: TextAlign.center, style: AppText.meta),
      ],
    );
  }

  Widget _row(String paper, String? said) => CompactRow(
        leading: IconTile(
            said == null
                ? Icons.description_outlined
                : said.isEmpty ? Icons.check_rounded : Icons.close_rounded,
            tone: said == null ? Tone.blue : said.isEmpty ? Tone.green : Tone.red,
            size: 40),
        title: paper,
        text: said == null
            ? 'Tap to open'
            : said.isEmpty ? 'Approved' : 'Sent back: ${said.toLowerCase()}',
        textColor: said != null && said.isNotEmpty ? AppColors.red : null,
        onTap: () => saved(
            context,
            SampleScope.of(context)
                .openPaper(widget.item.job! as JoiningPapers, paper)),
        trailing: said != null
            ? TextButton(
                onPressed: () => setState(() => _said.remove(paper)),
                child: const Text('Change'))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: 'Send back $paper',
                    onPressed: () => _reject(paper),
                    icon: const Icon(Icons.close_rounded, color: AppColors.red)),
                IconButton(
                    tooltip: 'Approve $paper',
                    onPressed: () => setState(() => _said[paper] = ''),
                    icon: const Icon(Icons.check_rounded, color: AppColors.green)),
              ]));
}

/// Joining papers that were decided before, newest first.
class CheckedPapersPage extends StatefulWidget {
  const CheckedPapersPage({super.key});
  @override
  State<CheckedPapersPage> createState() => _CheckedPapersPageState();
}

class _CheckedPapersPageState extends State<CheckedPapersPage> {
  static const _names = {
    'photo': 'Photo', 'marksheet': 'Marksheet', 'aadhaar': 'Aadhaar', 'pan': 'PAN',
  };
  String _query = '';
  @override
  Widget build(BuildContext context) => JobPage(title: 'Papers checked before', actions: const [], children: [
        SearchField(hint: 'Find a person, staff ID or dealership',
            onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 10),
        Loaded(
            load: (s) async => rowsOf(await s.get('/hr/onboarding/documents?queue=decided')),
            builder: (context, all) {
              final found = [
                for (final d in all)
                  if ('${d['employeeName']} ${d['employeeCode']} ${d['employeeUnit']}'
                      .toLowerCase().contains(_query)) d,
              ];
              return found.isEmpty
                  ? const Nothing('No papers here', 'They show up once they are checked')
                  : RowGroup(indent: 66, children: [
                      for (final d in found)
                        if (d['status'] == 'verified' case final yes)
                          LinkRow(yes ? Icons.check_rounded : Icons.undo_rounded,
                              '${d['employeeName']}, ${_names[d['docType']] ?? d['docType']}',
                              [
                                yes ? 'Approved' : 'Sent back',
                                if (d['verifiedAt'] != null) momentText(d['verifiedAt']),
                                if (!yes) textOf(d['rejectionReason']),
                              ].where((t) => t.isNotEmpty).join(', '),
                              tone: yes ? Tone.green : Tone.amber, onTap: () async {
                            final wrong =
                                await SampleScope.of(context).openCheckedPaper('${d['id']}');
                            if (wrong != null && context.mounted) showNote(context, wrong);
                          }),
                    ]);
            }),
      ]);
}
