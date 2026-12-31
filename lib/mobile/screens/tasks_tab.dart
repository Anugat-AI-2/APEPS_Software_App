import 'package:flutter/material.dart';

import '../compact.dart';
import '../components.dart';
import '../jobs.dart';
import '../kit.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';
import 'task_pages.dart';

/// Late first, then today, then later. Tap the circle to finish.
class TasksTab extends StatelessWidget {
  const TasksTab({super.key});

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final left = model.openTasks, late = model.lateTasks;
    final done = model.tasks.where((t) => t.done).toList();
    return CompactPage(
      title: 'Tasks',
      subtitle: left == 0
          ? 'All done'
          : '$left to do${late > 0 ? ', $late late' : ''}',
      onHelp: () => openHelp(context),
      footer: PrimaryButton('New task',
          icon: Icons.add_rounded, onPressed: () => open(context, const AddTaskPage())),
      children: [
        Container(
          decoration: heroCard(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                left == 0
                    ? 'You have finished everything'
                    : '${done.length} of ${model.tasks.length} done',
                style: AppText.pageTitle.copyWith(color: Colors.white)),
            const SizedBox(height: 8),
            ProgressLine(
                value: share(done.length, model.tasks.length),
                color: Colors.white,
                track: Colors.white24),
            const SizedBox(height: 7),
            Text(
                left == 0
                    ? 'New tasks will show up here.'
                    : 'Tap a circle when the work is done.',
                style: AppText.meta.copyWith(color: Colors.white70)),
          ]),
        ),
        for (final g in TaskGroup.values)
          ..._group(
              g.label, model.tasks.where((t) => t.group == g && !t.done).toList()),
        ..._group('Done', done),
      ],
    );
  }

  List<Widget> _group(String name, List<TaskItem> items) => [
        if (items.isNotEmpty) ...[
          GroupTitle(name),
          RowGroup(indent: 60, children: [for (final t in items) _TaskRow(t)]),
        ],
      ];
}

class _TaskRow extends StatelessWidget {
  const _TaskRow(this.task);
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final late = task.group == TaskGroup.late && !task.done;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 7, 14, 9),
      child: Row(children: [
        DoneCircle(task: task),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: () => open(context, TaskPage(task.id)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(task.title,
                style: AppText.row.copyWith(
                  color: task.done ? AppColors.inkMuted : null,
                  decoration: task.done ? TextDecoration.lineThrough : null)),
            const SizedBox(height: 1),
            Text.rich(
              TextSpan(children: [
                if (!task.done)
                  TextSpan(
                      text: '${task.due}  ',
                      style: TextStyle(
                          color: late ? AppColors.red : AppColors.ink,
                          fontWeight: FontWeight.w600)),
                TextSpan(text: task.from),
              ]),
              style: AppText.meta),
          ])),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
      ]),
    );
  }
}
