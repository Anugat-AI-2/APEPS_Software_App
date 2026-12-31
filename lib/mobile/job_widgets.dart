import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'components.dart';
import 'jobs.dart';
import 'lead_widgets.dart';
import 'theme.dart';
import 'widgets.dart';

/// A page for one job: Back and a name on top, the buttons always in reach.
class JobPage extends StatelessWidget {
  const JobPage({
    super.key,
    required this.title,
    required this.children,
    required this.actions,
    this.note = '',
    this.scroll,
  });
  final String title, note;
  final List<Widget> children, actions;
  final ScrollController? scroll;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.canvas,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded)),
          titleSpacing: 0,
          title: Text(title, style: AppText.section),
          actions: [
            if (note.isNotEmpty) Text(note, style: AppText.meta),
            const SizedBox(width: 16),
          ]),
        body: PageBackground(
          child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
        bottomNavigationBar: actions.isEmpty
            ? null
            : ColoredBox(
                color: AppColors.canvas,
                child: SafeArea(
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, a) in actions.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        a,
                      ],
                    ]),
                ),
              ),
      );
}

/// Switches between a few lists. Each part says how many are in it.
class Segments extends StatelessWidget {
  const Segments(this.items, {super.key, required this.index, required this.onTap});
  final List<(String, int)> items;
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: AppColors.wash, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final (i, (name, count)) in items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                child: Material(
                  color: i == index ? AppColors.black : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: SizedBox(
                      height: 38,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(count == 0 ? name : '$name  $count',
                              style: AppText.meta.copyWith(
                                  fontSize: 13,
                                  fontWeight: i == index ? FontWeight.w800 : FontWeight.w600,
                                  color: i == index
                                      ? Colors.white
                                      : AppColors.inkMuted))),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// A row of choices that slides sideways when there are many.
class PillRow extends StatelessWidget {
  const PillRow(this.names, {super.key, required this.selected, required this.onTap});
  final List<String> names;
  final String selected;
  final ValueChanged<String> onTap;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (i, n) in names.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoicePill(n, selected: n == selected, onTap: () => onTap(n)),
          ],
        ]),
      );
}

/// A box to fill in, with its name above and help or a mistake below.
class LabelField extends StatelessWidget {
  const LabelField(this.label, this.controller,
      {super.key, this.hint, this.help, this.error, this.money = false,
      this.number = false, this.capitals = false, this.email = false, this.lines = 1,
      this.onChanged});
  final String label;
  final TextEditingController controller;
  final String? hint, help, error;
  final bool money, number, capitals, email;
  final int lines;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label, style: AppText.row),
          const SizedBox(height: 6),
          Semantics(
            label: label,
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged?.call(),
              autocorrect: !email,
              autofillHints: email ? const [AutofillHints.username] : null,
              minLines: lines == 1 ? null : lines,
              maxLines: lines == 1 ? 1 : lines + 4,
              keyboardType: email ? TextInputType.emailAddress : lines > 1 ? TextInputType.multiline : money
                  ? TextInputType.number
                  : number
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : null,
              textCapitalization: capitals
                  ? TextCapitalization.characters
                  : TextCapitalization.sentences,
              inputFormatters: [
                if (money) const _IndianDigits(),
                if (number) FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                if (capitals) const _Capitals(),
              ],
              style: AppText.body.copyWith(color: AppColors.ink),
              decoration: InputDecoration(
                hintText: hint,
                prefixText: money ? '₹ ' : null,
                helperText: help,
                helperMaxLines: 3,
                helperStyle: AppText.meta,
                errorText: error,
                errorMaxLines: 3,
                errorStyle: AppText.meta.copyWith(color: AppColors.red))),
          ),
        ]),
      );
}

TextEditingValue _atEnd(String text) => TextEditingValue(
    text: text, selection: TextSelection.collapsed(offset: text.length));

class _IndianDigits extends TextInputFormatter {
  const _IndianDigits();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) =>
      _atEnd(groupDigits(now.text.replaceAll(RegExp(r'\D'), '')));
}

class _Capitals extends TextInputFormatter {
  const _Capitals();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) =>
      now.copyWith(text: now.text.toUpperCase());
}

/// The number in a money box, or null when it is empty.
int? moneyIn(TextEditingController c) =>
    int.tryParse(c.text.replaceAll(',', ''));

/// A coloured line that must be read first.
class Notice extends StatelessWidget {
  const Notice(this.icon, this.text, {super.key, required this.tone});
  final IconData icon;
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(13),
        decoration:
            BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 21, color: tone.fg),
          const SizedBox(width: 11),
          Expanded(
              child: Text(text, style: AppText.body.copyWith(color: AppColors.ink))),
        ]),
      );
}

/// "₹4.96 lakh" at the end of its line; both sides wrap when text is large.
class SumRow extends StatelessWidget {
  const SumRow(this.name, this.value, {super.key, this.strong = false});
  final String name, value;
  final bool strong;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(name, style: strong ? AppText.title : AppText.body)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: strong ? AppText.section : AppText.row)),
        ]),
      );
}

/// Asks why, with ready answers. Null means the person changed their mind.
Future<String?> askReason(BuildContext context,
        {required String title,
        required String text,
        required List<String> reasons,
        required String button}) =>
    showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _ReasonSheet(title, text, reasons, button));

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet(this.title, this.text, this.reasons, this.button);
  final String title, text, button;
  final List<String> reasons;
  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _own = TextEditingController();
  String _picked = '';

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final own = _own.text.trim();
    final reason = own.isEmpty ? _picked : own;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: AppText.pageTitle),
        Text(widget.text, style: AppText.body),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in widget.reasons)
            ChoicePill(r,
                selected: reason == r,
                onTap: () => setState(() {
                      _picked = r;
                      _own.clear();
                    })),
        ]),
        const SizedBox(height: 16),
        LabelField('Or write it yourself', _own, onChanged: () => setState(() {})),
        PrimaryButton(reason.isEmpty ? 'Choose a reason' : widget.button,
            onPressed: reason.isEmpty
                ? null
                : () => Navigator.of(context).pop(reason)),
      ]),
    );
  }
}
