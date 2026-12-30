import 'package:flutter/material.dart';

import '../components.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

/// Late first, then today, then later. Tap the circle to finish.
class TasksTab extends StatelessWidget {
  const TasksTab({super.key});

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final open = model.openTasks, late = model.lateTasks;
    final done = model.tasks.where((t) => t.done).toList();
    return TabPage(
      header: Column(children: [
        HeaderRow(
          title: 'Tasks',
          subtitle: open == 0
              ? 'All done'
              : '$open to do${late > 0 ? ', $late late' : ''}',
          onHelp: () => openHelp(context)),
        const SizedBox(height: 14),
      ]),
      children: [
        if (open > 0)
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Ring(
                value: done.length / model.tasks.length,
                size: 84,
                stroke: 9,
                color: const Color(0xFF1FA06A),
                track: AppColors.greenSoft,
                child: Text('${done.length}/${model.tasks.length}',
                    style: AppText.pageTitle)),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        done.isEmpty
                            ? 'Start with the late one'
                            : late > 0
                                ? 'Good start'
                                : 'You are on time',
                        style: AppText.section),
                    const SizedBox(height: 2),
                    const Text('Tap a circle when the work is done.',
                        style: AppText.body),
                  ]),
              ),
            ]),
          ),
        if (open == 0)
          AppCard(
            child: Column(children: [
              Image.asset('assets/mobile/pointing_clock.png',
                  height: 150, excludeFromSemantics: true),
              const SizedBox(height: 8),
              const Text('You have finished everything',
                  style: AppText.section, textAlign: TextAlign.center),
              const SizedBox(height: 2),
              const Text('New tasks will show up here.', style: AppText.body),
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
          SectionTitle(name),
          for (final t in items)
            Padding(
                padding: const EdgeInsets.only(bottom: 10), child: _TaskCard(t)),
        ],
      ];
}

class _TaskCard extends StatelessWidget {
  const _TaskCard(this.task);
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final late = task.group == TaskGroup.late && !task.done;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(6, 10, 16, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconButton(
          tooltip: task.done ? 'Mark as not done' : 'Mark as done',
          onPressed: () {
            model.toggleTask(task);
            if (task.done) {
              showNote(context, 'Task done',
                  action: 'Undo', onAction: () => model.toggleTask(task));
            }
          },
          icon: Icon(
              task.done ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 30,
              color: task.done
                  ? AppColors.green
                  : late
                      ? AppColors.red
                      : AppColors.inkMuted),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(task.title,
                  style: AppText.title.copyWith(
                    color: task.done ? AppColors.inkMuted : null,
                    decoration: task.done ? TextDecoration.lineThrough : null)),
              const SizedBox(height: 2),
              Text(task.from, style: AppText.meta),
              if (!task.done) ...[
                const SizedBox(height: 8),
                StatusPill(task.due,
                    icon: late
                        ? Icons.error_outline_rounded
                        : Icons.schedule_rounded,
                    tone: late
                        ? Tone.red
                        : task.group == TaskGroup.today
                            ? Tone.amber
                            : Tone.grey),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
