import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'compact.dart';
import 'components.dart';
import 'job_widgets.dart';
import 'dates.dart';
import 'lead_widgets.dart';
import 'sample_data.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// Loads what a page shows, and again after anything was saved. While it
/// waits it says so; when it cannot, it says why and offers another try.
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.load, required this.builder, this.about, this.page});

  /// The title, when this fills a whole page: there must be a way back while
  /// it loads.
  final String? page;
  final Future<T> Function(Store) load;
  final Widget Function(BuildContext context, T data) builder;

  /// What is asked for, such as a month. Another one loads again.
  final Object? about;
  @override
  State<Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<Loaded<T>> {
  int _saves = -1, _turn = 0;
  bool _has = false;
  late T _data;
  String? _wrong;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final model = SampleScope.of(context);
    if (model.saves != _saves) {
      _saves = model.saves;
      _load();
    }
  }

  @override
  void didUpdateWidget(Loaded<T> old) {
    super.didUpdateWidget(old);
    if (old.about != widget.about) {
      _has = false;
      _load();
    }
  }

  Future<void> _load() async {
    final turn = ++_turn;
    String? wrong;
    try {
      final data = await widget.load(SampleScope.of(context).store);
      if (turn != _turn) return;
      _data = data;
      _has = true;
    } on ApiProblem catch (e) {
      wrong = e.text;
    }
    if (mounted && turn == _turn) setState(() => _wrong = wrong);
  }

  @override
  Widget build(BuildContext context) {
    if (_has) return widget.builder(context, _data);
    if (widget.page case final title?) {
      return JobPage(title: title, actions: const [], children: [_waiting()]);
    }
    return _waiting();
  }

  Widget _waiting() {
    final wrong = _wrong;
    if (wrong == null) {
      return const Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: CircularProgressIndicator()));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.inkMuted),
        const SizedBox(height: 12),
        Text(wrong, textAlign: TextAlign.center, style: AppText.section),
        const SizedBox(height: 16),
        PrimaryButton('Try again', icon: Icons.refresh_rounded, onPressed: () {
          setState(() => _wrong = null);
          _load();
        }),
      ]),
    );
  }
}

/// Saves something and says [done], or why it did not work. [close] goes back
/// to the page before it.
Future<bool> send(BuildContext context, Future<void> Function(Store) work,
    {String? done, bool close = false}) async {
  final pages = Navigator.of(context);
  if (!await saved(context, SampleScope.of(context).send(work))) return false;
  if (close && context.mounted) pages.pop();
  if (done != null && pages.mounted) showNote(pages.context, done);
  return true;
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Asks once before something that is hard to take back.
/// Keeps a blank sheet on the phone, to fill in with Excel.
Future<void> keepSheet(
    BuildContext context, String name, Future<Uint8List> Function(Store) make) async {
  final model = SampleScope.of(context);
  try {
    final sheet = await make(model.store);
    final kept = await model.keepFile(name, sheet);
    if (kept && context.mounted) showNote(context, 'Saved as $name. Fill it in with Excel.');
  } on ApiProblem catch (e) {
    if (context.mounted) showNote(context, e.text);
  } catch (_) {
    if (context.mounted) showNote(context, 'This phone could not save the sheet.');
  }
}

/// Only the names on the first line.
Future<Uint8List> Function(Store) blankSheet(String columns) =>
    (_) async => utf8.encode('${columns.replaceAll(', ', ',')}\n');

Future<bool> sure(BuildContext context, String title, String text, String button) async =>
    await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheet) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Parts([
                Text(title, style: AppText.pageTitle),
                const SizedBox(height: 6),
                Text(text, style: AppText.body),
                const SizedBox(height: 16),
                PrimaryButton(button, onPressed: () => Navigator.of(sheet).pop(true)),
                TextButton(
                    onPressed: () => Navigator.of(sheet).pop(false), child: const Text('Not now')),
              ]),
            )) ??
    false;

/// One answer for a page that is already open. Says why when there is none.
Future<dynamic> ask(BuildContext context, String path) async {
  try {
    return await SampleScope.of(context).store.get(path);
  } on ApiProblem catch (e) {
    if (context.mounted) showNote(context, e.text);
    return null;
  }
}

/// "3 people", "1 person".
String peopleText(num n) => '$n ${n == 1 ? 'person' : 'people'}';

/// Parts of a page under each other.
class Parts extends StatelessWidget {
  const Parts(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
}

/// Where a list would be when there is nothing in it.
class Nothing extends StatelessWidget {
  const Nothing(this.title, this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String title, text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => RowGroup(children: [
        CompactRow(leading: IconTile(icon, tone: Tone.grey, size: 40), title: title, text: text),
      ]);
}

/// A row that leads somewhere.
class LinkRow extends StatelessWidget {
  const LinkRow(this.icon, this.title, this.text,
      {super.key, required this.onTap, this.tone = Tone.grey, this.leading});
  final IconData icon;
  final String title, text;
  final Tone tone;
  final Widget? leading;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => CompactRow(
      leading: leading ?? IconTile(icon, tone: tone, size: 40),
      title: title,
      text: text,
      onTap: onTap,
      trailing: onTap == null
          ? null
          : const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted));
}

/// Names and values in one card. Empty values are left out.
class FactCard extends StatelessWidget {
  const FactCard(this.facts, {super.key});
  final List<(String, String)> facts;
  @override
  Widget build(BuildContext context) => RowGroup(children: [
        for (final (name, value) in facts)
          if (value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: Text(name, style: AppText.body)),
                Expanded(flex: 4, child: Text(value, style: AppText.row)),
              ]),
            ),
      ]);
}

/// Facts two to a line, each with its name above it.
class FactGrid extends StatelessWidget {
  const FactGrid(this.facts, {super.key});
  final List<(String, String)> facts;
  @override
  Widget build(BuildContext context) {
    final shown = facts.where((f) => f.$2.isNotEmpty).toList();
    Widget cell((String, String) f) => Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Overline(f.$1),
              const SizedBox(height: 2),
              Text(f.$2, style: AppText.row),
            ]),
          ),
        );
    return RowGroup(indent: 0, children: [
      for (var i = 0; i < shown.length; i += 2)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cell(shown[i]),
            if (i + 1 < shown.length) ...[
              const VerticalDivider(width: 1, thickness: 1, color: AppColors.wash),
              cell(shown[i + 1]),
            ],
          ]),
        ),
    ]);
  }
}

/// "14 of 20" with a bar under it.
class GoalRow extends StatelessWidget {
  const GoalRow(this.name, this.done, this.goal,
      {super.key, this.color = AppColors.blue});
  final String name;
  final num done, goal;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(name, style: AppText.meta)),
            Text(goal == 0 ? '$done, no target' : '$done of $goal', style: AppText.row),
          ]),
          const SizedBox(height: 5),
          ProgressLine(
              value: goal == 0 ? 0 : done / goal, color: color, track: AppColors.wash),
        ]),
      );
}

/// Looks like a box to fill in, and opens a list or a calendar.
class PickField extends StatelessWidget {
  const PickField(this.label, this.value,
      {super.key, required this.onTap, this.hint = 'Choose', this.icon, this.error});
  final String label, hint;
  final String? value, error;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        // The words above the box open it too.
        excludeFromSemantics: true,
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label, style: AppText.row),
          const SizedBox(height: 6),
          Semantics(
            button: true,
            label: '$label: ${value ?? hint}',
            excludeSemantics: true,
            onTap: onTap,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: InputDecorator(
                decoration: InputDecoration(
                    errorText: error,
                    suffixIcon: Icon(icon ?? Icons.expand_more_rounded)),
                child: Text(value ?? hint,
                    style: AppText.body.copyWith(
                        color: value == null ? AppColors.inkMuted : AppColors.ink)),
              ),
            ),
          ),
        ])),
      );
}

class Choice<T> {
  const Choice(this.value, this.title, [this.text = '', this.icon]);
  final T value;

  /// Null shows the initials, which is right for people.
  final IconData? icon;
  final String title, text;
}

/// A sheet with one list to choose from, and a search when it is long.
Future<Choice<T>?> pickOne<T>(
        BuildContext context, String title, List<Choice<T>> choices) =>
    showModalBottomSheet<Choice<T>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _PickSheet(title, choices));

class _PickSheet<T> extends StatefulWidget {
  const _PickSheet(this.title, this.choices);
  final String title;
  final List<Choice<T>> choices;
  @override
  State<_PickSheet<T>> createState() => _PickSheetState<T>();
}

class _PickSheetState<T> extends State<_PickSheet<T>> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final found = widget.choices
        .where((c) => '${c.title} ${c.text}'.toLowerCase().contains(_query))
        .toList();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: AppText.pageTitle),
          const SizedBox(height: 10),
          if (widget.choices.length > 8) ...[
            SearchField(hint: 'Search', onChanged: (q) => setState(() => _query = q)),
            const SizedBox(height: 10),
          ],
          if (found.isEmpty) const Text('Nothing found', style: AppText.body),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final c in found)
                CompactRow(
                    leading: c.icon == null
                        ? Monogram(c.title, size: 40)
                        : IconTile(c.icon!, size: 40),
                    title: c.title,
                    text: c.text,
                    onTap: () => Navigator.of(context).pop(c)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Gives back what was typed in small letters.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => TextField(
      onChanged: (t) => onChanged(t.trim().toLowerCase()),
      textInputAction: TextInputAction.search,
      style: AppText.body.copyWith(color: AppColors.ink),
      decoration:
          InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search_rounded)));
}

/// [back] is for something that already happened, such as an old order.
Future<DateTime?> pickDay(BuildContext context,
        {DateTime? now, int days = 365, bool back = false}) =>
    showDatePicker(
        context: context,
        initialDate: now ?? SampleModel.today,
        firstDate: back ? DateTime(1990) : SampleModel.today,
        lastDate: back ? SampleModel.today : SampleModel.inDays(days));

/// Minutes after midnight.
Future<int?> pickMinutes(BuildContext context) async {
  final t = await showTimePicker(
      context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
  return t == null ? null : t.hour * 60 + t.minute;
}

/// "4:30 PM", as the server keeps times.
Future<String?> pickTime(BuildContext context) async {
  final t = await pickMinutes(context);
  return t == null ? null : clock(t ~/ 60, t % 60).toUpperCase();
}

/// One way to make a list shorter, such as the district. [of] says where a
/// row belongs; it may belong to several places, or to none.
class Sieve<T> {
  const Sieve(this.name, this.of, {this.order = const []});
  final String name;
  final Iterable<String> Function(T) of;

  /// The answers from first to last. Without it they go by the alphabet.
  final List<String> order;
}

/// A row of small buttons above a list. Each one opens its choices.
class Sieves<T> extends StatelessWidget {
  const Sieves(this.rows, this.by, {super.key, required this.picked, required this.onChanged});
  final List<T> rows;
  final List<Sieve<T>> by;

  /// What was chosen, by the name of the sieve. This widget changes it.
  final Map<String, String> picked;
  final VoidCallback onChanged;

  static bool lets<T>(T row, List<Sieve<T>> by, Map<String, String> picked) =>
      by.every((s) => picked[s.name] == null || s.of(row).contains(picked[s.name]));

  Future<void> _ask(BuildContext context, Sieve<T> s) async {
    final counts = <String, int>{};
    for (final r in rows) {
      for (final v in s.of(r).toSet()) {
        if (v.isNotEmpty) counts[v] = (counts[v] ?? 0) + 1;
      }
    }
    final names = s.order.isEmpty
        ? (counts.keys.toList()..sort())
        : [for (final v in s.order) if (counts.containsKey(v)) v];
    final now = await pickOne(context, s.name, [
      const Choice('', 'Show all', '', Icons.done_all_rounded),
      for (final v in names)
        Choice(v, v, '${counts[v]}', picked[s.name] == v
            ? Icons.check_circle_rounded : Icons.filter_list_rounded),
    ]);
    if (now == null) return;
    now.value.isEmpty ? picked.remove(s.name) : picked[s.name] = now.value;
    onChanged();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (i, s) in by.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoicePill(picked[s.name] ?? s.name,
                opens: true, selected: picked[s.name] != null, onTap: () => _ask(context, s)),
          ],
          if (picked.isNotEmpty)
            TextButton(
                onPressed: () {
                  picked.clear();
                  onChanged();
                },
                child: const Text('Clear')),
        ]),
      );
}

/// The same steps as on the website.
const moneySteps = [
  'Under ₹25 lakh', '₹25 lakh to ₹1 Cr', '₹1 Cr to ₹5 Cr', 'Over ₹5 Cr', 'No value yet',
];
String moneyStep(num rupees) => moneySteps[rupees <= 0 ? 4
    : rupees < 2500000 ? 0 : rupees < 10000000 ? 1 : rupees < 50000000 ? 2 : 3];

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];
String monthName(DateTime m) => '${_monthNames[m.month - 1]} ${m.year}';
DateTime get thisMonth => DateTime(SampleModel.today.year, SampleModel.today.month);

/// "12 Dec 2026"
String plainDate(Object? v) {
  if (v == null) return '';
  final d = dayOf(v);
  return '${d.day} ${_monthNames[d.month - 1].substring(0, 3)} ${d.year}';
}

/// "Today, 3:40 pm" or "Tue, 29 Dec, 3:40 pm".
String momentText(Object? v) {
  final d = inIndia(v);
  final ago = SampleModel.today.difference(DateTime(d.year, d.month, d.day)).inDays;
  return '${ago == 0 ? 'Today' : ago == 1 ? 'Yesterday' : shortDate(d)}, '
      '${clock(d.hour, d.minute)}';
}

/// Arrows to the month before and after.
class MonthSwitch extends StatelessWidget {
  const MonthSwitch(this.month, {super.key, required this.onChanged, this.ahead = 0});
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  /// How many months after this one may be opened.
  final int ahead;
  @override
  Widget build(BuildContext context) {
    final next = DateTime(month.year, month.month + 1);
    final last = DateTime(thisMonth.year, thisMonth.month + ahead);
    return Row(children: [
      IconButton(
          tooltip: 'Month before',
          onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
          icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
          child: Text(monthName(month),
              textAlign: TextAlign.center, style: AppText.section)),
      IconButton(
          tooltip: 'Month after',
          onPressed: next.isAfter(last) ? null : () => onChanged(next),
          icon: const Icon(Icons.chevron_right_rounded)),
    ]);
  }
}

/// A whole month. [marks] gives a day its colour and says what it means.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar(this.month, {super.key, required this.marks, this.onTap});
  final DateTime month;
  final Map<int, (Tone, String)> marks;
  final ValueChanged<int>? onTap;
  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month), days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1, weeks = ((lead + days) / 7).ceil();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      child: Column(children: [
        Row(children: [
          for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(
                child: Center(
                    child: ExcludeSemantics(child: Text(d, style: AppText.meta)))),
        ]),
        const SizedBox(height: 4),
        for (var w = 0; w < weeks; w++)
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _cell(w * 7 + i - lead + 1, days)),
          ]),
      ]),
    );
  }

  Widget _cell(int day, int days) {
    if (day < 1 || day > days) return const SizedBox(height: 44);
    final mark = marks[day];
    final today = DateUtils.isSameDay(
        DateTime(month.year, month.month, day), SampleModel.today);
    return Semantics(
      button: onTap != null,
      label: '$day${mark == null ? '' : ', ${mark.$2}'}',
      excludeSemantics: true,
      onTap: onTap == null ? null : () => onTap!(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap == null ? null : () => onTap!(day),
        child: SizedBox(
          height: 44,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: mark?.$1.bg,
                borderRadius: BorderRadius.circular(12),
                border: today ? Border.all(color: AppColors.black, width: 2) : null),
              child: Text('$day',
                  textScaler: TextScaler.noScaling,
                  style: AppText.row.copyWith(color: mark?.$1.fg ?? AppColors.inkMuted))),
          ),
        ),
      ),
    );
  }
}

/// What the colours of a calendar mean.
class CalendarKey extends StatelessWidget {
  const CalendarKey(this.items, {super.key});
  final List<(Tone, String)> items;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
        child: Wrap(spacing: 14, runSpacing: 6, children: [
          for (final (tone, name) in items)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 14, height: 14,
                  decoration: BoxDecoration(
                      color: tone.bg,
                      border: Border.all(color: tone.fg.withValues(alpha: .4)),
                      borderRadius: BorderRadius.circular(5))),
              const SizedBox(width: 6),
              Flexible(child: Text(name, style: AppText.meta)),
            ]),
        ]),
      );
}

/// A password that can be shown while typing.
class PasswordField extends StatefulWidget {
  const PasswordField(this.label, this.controller,
      {super.key, this.error, this.onChanged, this.isNew = false});
  final String label;
  final TextEditingController controller;
  final String? error;
  final bool isNew;
  final VoidCallback? onChanged;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _shown = false;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.label, style: AppText.row),
          const SizedBox(height: 6),
          Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              obscureText: !_shown,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: [
                widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
              ],
              onChanged: (_) => widget.onChanged?.call(),
              style: AppText.body.copyWith(color: AppColors.ink),
              decoration: InputDecoration(
                errorText: widget.error,
                errorMaxLines: 3,
                errorStyle: AppText.meta.copyWith(color: AppColors.red),
                suffixIcon: IconButton(
                    tooltip: _shown ? 'Hide password' : 'Show password',
                    onPressed: () => setState(() => _shown = !_shown),
                    icon: Icon(_shown
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined))),
            ),
          ),
        ]),
      );
}

/// Null when it is good enough. The same rule as on the website.
String? passwordProblem(String p) => p.length < 8
    ? 'Use at least 8 characters.'
    : !p.contains(RegExp('[A-Z]')) || !p.contains(RegExp('[a-z]'))
        ? 'Use a capital letter and a small letter.'
        : !p.contains(RegExp('[0-9]')) ? 'Use at least one number.' : null;

// ---- Other apps on the phone ----

Future<void> _leave(BuildContext context, Uri to, String wrong) async {
  var opened = false;
  try {
    opened = await launchUrl(to, mode: LaunchMode.externalApplication);
  } on Exception {
    // Said below.
  }
  if (!opened && context.mounted) showNote(context, wrong);
}

/// Ten digits, or null.
String? _digits(String? phone) {
  final all = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  return all.length < 10 ? null : all.substring(all.length - 10);
}

void _noNumber(BuildContext context, String who) => showNote(
    context, 'There is no phone number for $who yet.');

void callPerson(BuildContext context, String who, String? phone) {
  final n = _digits(phone);
  if (n == null) return _noNumber(context, who);
  _leave(context, Uri.parse('tel:+91$n'), 'This phone cannot make calls.');
}

void messagePerson(BuildContext context, String who, String? phone, [String text = '']) {
  final n = _digits(phone);
  if (n == null) return _noNumber(context, who);
  _leave(context, Uri.https('wa.me', '/91$n', text.isEmpty ? null : {'text': text}),
      'WhatsApp could not be opened.');
}

void showTheWay(BuildContext context, String place) => _leave(
    context,
    Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': place}),
    'The map could not be opened.');

void openLink(BuildContext context, String link) => link.isEmpty
    ? showNote(context, 'The samples do not have this. The server has the real one.')
    : _leave(context, Uri.parse(link), 'This phone could not open it.');

/// The server's name for a role, in words.
String roleName(String code) => switch (code) {
      'sales_manager' => 'Sales Manager',
      'sales_executive' => 'Sales Coordinator',
      'gm_sales' => 'GM - Sales',
      'finance_manager' => 'Finance Manager',
      'finance_executive' => 'Finance Executive',
      'hr_manager' => 'HR & Admin Manager',
      'ceo' => 'Managing Director / CEO',
      'pending' => 'Waiting for a role',
      _ => code.isEmpty || code == 'null'
          ? 'Staff'
          : code[0].toUpperCase() + code.substring(1).replaceAll('_', ' '),
    };

const leaveNames = {
  'cl': 'Casual leave', 'sl': 'Sick leave', 'el': 'Earned leave',
  'comp_off': 'Comp off', 'lwp': 'Leave without pay',
};
