import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'blobs.dart';
import 'components.dart';
import 'sample_data.dart';
import 'theme.dart';
import 'widgets.dart';

/// The page every tab shares: plain title, Help in the corner, then groups.
class CompactPage extends StatelessWidget {
  const CompactPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onHelp,
    required this.children,
    this.footer,
  });

  /// Stays above the bar while the page scrolls.
  final Widget? footer;
  final String title, subtitle;
  final VoidCallback onHelp;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    // Opened from another page instead of the menu, it brings its own frame.
    // Without one, text has yellow lines under it.
    if (Scaffold.maybeOf(context) == null) {
      return Scaffold(body: PageBackground(child: Builder(builder: _page)));
    }
    return _page(context);
  }

  Widget _page(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Stack(children: [
        // The page stops below the phone's own clock and battery.
        Positioned.fill(top: pad.top, child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            16, 10, 16, pad.bottom + (footer == null ? 12 : 84)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (ModalRoute.of(context)?.isFirst ?? true)
              const SizedBox(width: 4)
            else
              const BackButton(),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.pageTitle),
                const SizedBox(height: 3),
                Row(children: [
                  const Swash(),
                  const SizedBox(width: 9),
                  Flexible(child: Text(subtitle, style: AppText.meta)),
                ]),
              ]),
            ),
            HelpPill(onPressed: onHelp),
          ]),
          const SizedBox(height: 12),
          ...children,
        ]),
        )),
        if (footer != null)
          Positioned(
              left: 16, right: 16, bottom: pad.bottom + 10,
              child: Align(
                  alignment: Alignment.centerRight,
                  child: IntrinsicWidth(child: footer!))),
      ]),
    );
  }
}

class HelpPill extends StatelessWidget {
  const HelpPill({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => TextButton.icon(
        style: TextButton.styleFrom(
          backgroundColor: AppColors.wash,
          shape: const StadiumBorder(),
          minimumSize: const Size(48, 36),
          textStyle: AppText.button.copyWith(fontSize: 13),
          padding: const EdgeInsets.symmetric(horizontal: 12)),
        onPressed: onPressed,
        icon: const Icon(Icons.help_outline_rounded, size: 17),
        label: const Text('Help'));
}

/// Round button with its word underneath.
class RoundAction extends StatelessWidget {
  const RoundAction(this.icon, this.label,
      {super.key, required this.onTap, this.main = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool main;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: main ? AppColors.marigold : AppColors.wash),
                  child: Icon(icon,
                      size: 20, color: AppColors.ink)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      style: AppText.meta.copyWith(
                          color: AppColors.ink, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      );
}

/// Several rows in one white card with thin lines between them.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children, this.indent = 14});
  final List<Widget> children;
  final double indent;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(color: AppColors.line),
          boxShadow: cardShadow),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(cardRadius),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, indent: indent, color: AppColors.wash),
              child,
            ],
          ]),
        ),
      );
}

/// Title over one short line, something small on each side.
class CompactRow extends StatelessWidget {
  const CompactRow({
    super.key,
    required this.leading,
    required this.title,
    required this.text,
    this.trailing,
    this.onTap,
    this.textColor,
    this.struck = false,
  });
  final Widget leading;
  final String title, text;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? textColor;
  final bool struck;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
          child: Row(children: [
            SizedBox(
              width: 36,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: leading)),
            const SizedBox(width: 11),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: AppText.row.copyWith(
                        color: struck ? AppColors.inkMuted : null,
                        decoration: struck ? TextDecoration.lineThrough : null)),
                  Text(text, style: AppText.meta.copyWith(color: textColor)),
                ]),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      );
}

/// Small to look at, still a full-size target for the thumb.
class SmallButton extends StatelessWidget {
  const SmallButton(this.label,
      {super.key, required this.onPressed, this.soft = false});
  final String label;
  final VoidCallback onPressed;
  final bool soft;
  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: soft ? AppColors.wash : AppColors.black,
          foregroundColor: soft ? AppColors.ink : Colors.white,
          minimumSize: const Size(54, 32),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: const StadiumBorder(),
          textStyle: AppText.button.copyWith(fontSize: 13)),
        onPressed: onPressed,
        child: Text(label));
}

class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text,
      {super.key, this.count = 0, this.action, this.onAction});
  final String text;
  final String? action;
  final int count;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 6),
        child: Row(children: [
          Flexible(
              flex: action == null ? 1 : 0,
              child: Text(text, style: AppText.section)),
          if (count > 0) ...[const SizedBox(width: 6), CountBadge(count)],
          const SizedBox(width: 8, height: 38),
          if (action != null) Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.inkMuted,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textStyle: AppText.meta.copyWith(fontWeight: FontWeight.w600)),
                onPressed: onAction,
                child: Text(action!))),
          ),
        ]),
      );
}

/// The circle that finishes a task, with Undo for a wrong tap.
class DoneCircle extends StatelessWidget {
  const DoneCircle({super.key, required this.task});
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    return IconButton(
      tooltip: task.done ? 'Mark as not done' : 'Mark as done',
      // In line with the ticks and arrows of the other rows.
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 3),
      onPressed: () async {
        if (!await saved(context, model.toggleTask(task)) || !context.mounted) return;
        if (model.isLive) return showNote(context, 'Task finished');
        if (task.done) {
          showNote(context, 'Task done',
              action: 'Undo', onAction: () => model.toggleTask(task));
        }
      },
      icon: Icon(task.done ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 26,
          color: task.done
              ? AppColors.green
              : task.group == TaskGroup.late
                  ? AppColors.red
                  : const Color(0xFF9AA5B5)));
  }
}

/// "Which customer?" for the shortcuts on Home.
Future<Lead?> pickCustomer(BuildContext context, String job) =>
    showModalBottomSheet<Lead>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text('$job: which customer?', style: AppText.pageTitle)),
          for (final l in SampleScope.of(sheet).leads)
            CompactRow(
              leading: Monogram(l.customer, size: 40),
              title: l.customer,
              text: '${l.contact}, ${l.place}',
              onTap: () => Navigator.of(sheet).pop(l),
              trailing: const Icon(Icons.chevron_right_rounded,
                  color: AppColors.inkMuted)),
        ]),
      ),
    );
