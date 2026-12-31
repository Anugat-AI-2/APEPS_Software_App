import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../store.dart';
import '../task_words.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';
import 'task_pages.dart';

/// Your own work, late first. Then what you gave to others, and for whoever
/// may see it, everybody's work.
class TasksTab extends StatefulWidget {
  const TasksTab({super.key});
  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  int _part = 0;
  String _find = '';
  final _picked = <String, String>{};

  static final _sieves = [
    Sieve<TaskItem>('Status', (t) => [taskState(t.status)],
        order: [for (final s in taskStates.values) s.$1]),
    Sieve<TaskItem>('Priority', (t) => [t.priority], order: TaskWords.priorities),
    Sieve<TaskItem>('Customer', (t) => [t.customer]),
  ];

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final left = model.openTasks, late = model.lateTasks;
    return CompactPage(
      title: 'Tasks',
      subtitle: left == 0
          ? 'All done'
          : '$left to do${late > 0 ? ', $late late' : ''}',
      onHelp: () => openHelp(context),
      footer: PrimaryButton('New task',
          icon: Icons.add_rounded, onPressed: () => open(context, const AddTaskPage())),
      children: [
        Segments([
          ('Mine', left), const ('I gave', 0),
          if (model.may('tasks.read_all')) const ('Everyone', 0),
        ], index: _part, onTap: (i) => setState(() => _part = i)),
        const SizedBox(height: 12),
        if (_part == 0) ..._mine(model)
        else TaskList(_part == 1 ? 'assigned_by_me' : 'all', key: ValueKey(_part)),
      ],
    );
  }

  List<Widget> _mine(SampleModel model) {
    final left = model.openTasks, done = model.tasks.where((t) => t.done).length;
    final shown = [
      for (final t in model.tasks)
        if ('${t.title} ${t.customer} ${t.from}'.toLowerCase().contains(_find) &&
            Sieves.lets(t, _sieves, _picked)) t,
    ];
    return [
      BlobCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              left == 0
                  ? 'You have finished everything'
                  : '${done} of ${model.tasks.length} done',
              style: AppText.pageTitle.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          ProgressLine(
              value: share(done, model.tasks.length),
              color: Colors.white,
              track: Colors.white24),
          const SizedBox(height: 7),
          Text(
              left == 0
                  ? 'New tasks will show up here.'
                  : 'Tap a circle when the work is done.',
              style: AppText.meta.copyWith(color: Colors.white)),
        ]),
      ),
      if (model.tasks.isNotEmpty) ...[
        const SizedBox(height: 12),
        SearchField(hint: 'Search your tasks', onChanged: (t) => setState(() => _find = t)),
        const SizedBox(height: 10),
        Sieves(model.tasks, _sieves, picked: _picked, onChanged: () => setState(() {})),
      ],
      if (shown.isEmpty && model.tasks.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Nothing('No task fits', 'Search for something else, or clear the filters'),
      ],
      for (final g in TaskGroup.values)
        ..._group(g.label, shown.where((t) => t.group == g && !t.done).toList()),
      ..._group('Done', shown.where((t) => t.done).toList()),
      const SizedBox(height: 12),
      RowGroup(children: [
        LinkRow(Icons.history_rounded, 'All my tasks', 'Also the ones finished earlier',
            onTap: () => open(context, const JobPage(title: 'All my tasks', actions: [],
                children: [TaskList('assigned_to_me')]))),
      ]),
    ];
  }

  List<Widget> _group(String name, List<TaskItem> items) => [
        if (items.isNotEmpty) ...[
          GroupTitle(name),
          RowGroup(indent: 60, children: [
            for (final t in items)
              _TaskRow(
                  leading: DoneCircle(task: t),
                  id: t.id,
                  words: TaskWords(t.title, priority: t.priority, customer: t.customer),
                  struck: t.done,
                  first: t.done ? '' : t.due,
                  red: t.group == TaskGroup.late,
                  rest: t.from),
          ]),
        ],
      ];
}

/// Tasks straight from the server: what somebody gave to others, everybody's
/// work, or all that somebody ever had to do.
class TaskList extends StatefulWidget {
  const TaskList(this.view, {super.key});
  final String view;
  @override
  State<TaskList> createState() => _TaskListState();
}

class _TaskListState extends State<TaskList> {
  static const _most = 200;
  String _find = '';
  int _shown = 40;
  final _picked = <String, String>{};

  bool get _own => widget.view == 'assigned_to_me';

  static String _who(Json t) => textOf(t['assigneeName']);
  static String _when(Json t) {
    if (taskOver(t['status'])) return '';
    if (t['isOverdue'] == true) return 'Late';
    if (t['deadlineDate'] == null) return 'No date';
    final day = dayOf(t['deadlineDate']);
    return day == SampleModel.today
        ? 'Today'
        : day.isAfter(SampleModel.inDays(7)) ? 'After 7 days' : 'In 7 days';
  }

  late final _sieves = [
    Sieve<Json>('Status', (t) => [taskState(t['status'])],
        order: [for (final s in taskStates.values) s.$1]),
    if (!_own) Sieve<Json>('Person', (t) => [_who(t)]),
    Sieve<Json>('Due', (t) => [_when(t)],
        order: const ['Late', 'Today', 'In 7 days', 'After 7 days', 'No date']),
    Sieve<Json>('Priority', (t) => [TaskWords.read(t['title']).priority],
        order: TaskWords.priorities),
  ];

  static String _heap(Json t) => switch (t['status']) {
        'in_review' => 'Waiting for a check',
        'closed' => 'Finished',
        'cancelled' => 'Called off',
        _ => t['isOverdue'] == true ? 'Late' : 'Not finished',
      };

  @override
  Widget build(BuildContext context) => Loaded(
      load: (s) => s.get('/tasks?view=${widget.view}&limit=$_most'),
      builder: (context, data) {
        final all = rowsOf(data);
        final total = data is Map && data['total'] is num ? (data['total'] as num).toInt() : all.length;
        // Work for yourself is under "Mine", not under what you gave to others.
        final rows = widget.view == 'assigned_by_me'
            ? all.where((t) => t['isSelfAssigned'] != true).toList() : all;
        if (rows.isEmpty) {
          return Nothing(_own ? 'No tasks yet' : 'No work given yet',
              _own ? 'Tasks for you show up here' : 'Tap "New task" to give work to somebody',
              icon: Icons.task_alt_rounded);
        }
        final fit = [
          for (final t in rows)
            if ('${t['title']} ${t['description'] ?? ''} ${t['assigneeName']} ${t['assignerName']}'
                    .toLowerCase().contains(_find) &&
                Sieves.lets(t, _sieves, _picked)) t,
        ];
        const heaps = ['Waiting for a check', 'Late', 'Not finished', 'Finished', 'Called off'];
        final shown = [for (final h in heaps) ...fit.where((t) => _heap(t) == h)].take(_shown);
        return Parts([
          SearchField(hint: 'Search by task, person or customer',
              onChanged: (t) => setState(() => _find = t)),
          const SizedBox(height: 10),
          Sieves(rows, _sieves, picked: _picked, onChanged: () => setState(() {})),
          if (fit.isEmpty) ...[
            const SizedBox(height: 12),
            const Nothing('No task fits', 'Search for something else, or clear the filters'),
          ],
          for (final h in heaps)
            if (shown.any((t) => _heap(t) == h)) ...[
              GroupTitle(h, count: fit.where((t) => _heap(t) == h).length),
              RowGroup(indent: 60, children: [
                for (final t in shown) if (_heap(t) == h) _row(t),
              ]),
            ],
          if (fit.length > _shown) ...[
            const SizedBox(height: 10),
            QuietButton('Show more', () => setState(() => _shown += 40)),
          ],
          if (total > all.length)
            Padding(
                padding: const EdgeInsets.all(12),
                child: Text('This shows ${all.length} of $total tasks.', style: AppText.meta)),
        ]);
      });

  Widget _row(Json t) {
    final (state, tone) = taskStates[t['status']] ?? ('${t['status']}', Tone.grey);
    final late = t['isOverdue'] == true && !taskOver(t['status']);
    return _TaskRow(
        leading: Padding(
            padding: const EdgeInsets.all(8), child: IconTile(Icons.flag_outlined, tone: late ? Tone.red : tone, size: 32)),
        id: '${t['id']}',
        words: TaskWords.read(t['title'], t['description']),
        struck: t['status'] == 'closed',
        first: state,
        red: late,
        rest: [
          _own ? t['isSelfAssigned'] == true ? 'Added by you' : 'From ${t['assignerName']}'
              : _who(t),
          if (widget.view == 'all' && t['isSelfAssigned'] != true) 'from ${t['assignerName']}',
          if (t['deadlineDate'] != null) '${late ? 'was due' : 'due'} ${plainDate(t['deadlineDate'])}',
        ].join(', '));
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.leading, required this.id, required this.words,
      required this.first, required this.rest, this.red = false, this.struck = false});
  final Widget leading;
  final String id, first, rest;
  final TaskWords words;
  final bool red, struck;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => open(context, TaskPage(id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 7, 14, 9),
          child: Row(children: [
            leading,
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (words.priority != TaskWords.normal && !struck) ...[
                  PriorityMark(words.priority),
                  const SizedBox(height: 3),
                ],
                Text(words.title,
                    style: AppText.row.copyWith(
                        color: struck ? AppColors.inkMuted : null,
                        decoration: struck ? TextDecoration.lineThrough : null)),
                const SizedBox(height: 1),
                Text.rich(
                    TextSpan(children: [
                      if (first.isNotEmpty)
                        TextSpan(
                            text: '$first  ',
                            style: TextStyle(
                                color: red ? AppColors.red : AppColors.ink,
                                fontWeight: FontWeight.w600)),
                      TextSpan(text: [
                        if (words.customer.isNotEmpty) words.customer, rest,
                      ].join(', ')),
                    ]),
                    style: AppText.meta),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
          ]),
        ),
      );
}
