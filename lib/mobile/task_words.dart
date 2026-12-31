import 'package:flutter/material.dart';

import 'sample_data.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// The server has no place for how urgent a task is or which customer it is
/// for. The website writes both into the words of the task, so the app reads
/// and writes them in the same way.
class TaskWords {
  const TaskWords(this.title, {this.priority = normal, this.customer = '', this.details = ''});

  factory TaskWords.read(Object? title, [Object? description]) {
    final words = textOf(title), mark = _mark.firstMatch(words);
    final text = textOf(description), who = _who.firstMatch(text);
    final level = mark?[1]?.toLowerCase();
    return TaskWords(mark == null ? words : words.substring(mark.end),
        priority: priorities.firstWhere((p) => p.toLowerCase() == level, orElse: () => normal),
        customer: who?[1]?.trim() ?? '',
        details: who == null ? text.trim() : text.replaceRange(who.start, who.end, '').trim());
  }

  static const normal = 'Medium';
  static const priorities = ['Urgent', 'High', normal, 'Low'];
  static final _mark = RegExp(r'^\[(Urgent|High|Medium|Low)\]\s*', caseSensitive: false);
  static final _who = RegExp(r'^(?:Customer / Company|Client / Account):[ \t]*(.*)$\n?',
      caseSensitive: false, multiLine: true);

  final String title, priority, customer, details;

  String get asTitle => priority == normal ? title : '[$priority] $title';
  String? get asDescription {
    final all = [
      if (customer.isNotEmpty) 'Customer / Company: $customer',
      if (details.isNotEmpty) details,
    ].join('\n\n');
    return all.isEmpty ? null : all;
  }
}

/// The server's words for how a task stands, in plain ones.
const taskStates = {
  'assigned': ('Not started', Tone.grey), 'in_progress': ('Being done', Tone.blue),
  'in_review': ('Waiting for a check', Tone.amber), 'delayed': ('Delayed', Tone.red),
  'closed': ('Finished', Tone.green), 'cancelled': ('Called off', Tone.grey),
};
String taskState(Object? status) => taskStates['$status']?.$1 ?? '$status';
bool taskOver(Object? status) => status == 'closed' || status == 'cancelled';

Tone priorityTone(String p) => switch (p) {
      'Urgent' => Tone.red, 'High' => Tone.amber, 'Low' => Tone.grey, _ => Tone.blue,
    };

/// Whoever gave the task may change it, and whoever sees everybody's work.
bool mayChangeTask(SampleModel model, Json t) =>
    !taskOver(t['status']) &&
    (t['assignerId'] == model.personId || model.may('tasks.read_all'));

/// "Urgent" in front of a title. Nothing for an ordinary task.
class PriorityMark extends StatelessWidget {
  const PriorityMark(this.priority, {super.key});
  final String priority;
  @override
  Widget build(BuildContext context) {
    final tone = priorityTone(priority);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(6)),
      child: Text(priority,
          style: AppText.meta.copyWith(color: tone.fg, fontWeight: FontWeight.w700)));
  }
}
