import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../dates.dart';
import '../jobs.dart';
import '../sample_data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'help_page.dart';

/// HR marks the whole team here: everyone present in one tap, then the few
/// who are not.
class AttendanceTab extends StatefulWidget {
  const AttendanceTab({super.key});
  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  final _search = TextEditingController();

  /// Days before today.
  int _ago = SampleModel.isDayOff(SampleModel.today) ? 1 : 0;

  /// Chosen but not saved.
  final Map<String, DayMark> _new = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _move(int by) async {
    if (_new.isNotEmpty) {
      return showNote(context, 'Save these marks first',
          action: 'Clear', onAction: () => setState(_new.clear));
    }
    if (await saved(context, SampleScope.of(context).openDay(_ago + by)) && mounted) {
      setState(() => _ago += by);
    }
  }

  Future<void> _choose(Staff s, DayMark? now) async {
    final mark = await showModalBottomSheet<DayMark>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: AppText.pageTitle),
              Text('${s.job}, ${s.place}', style: AppText.body),
            ])),
          for (final m in DayMark.values)
            CompactRow(
              leading: IconTile(_icon(m), tone: _tone(m), size: 40),
              title: m.label,
              text: switch (m) {
                DayMark.present => 'Worked this day',
                DayMark.holiday => 'The office was closed',
                DayMark.compOff => 'Uses a day off they earned',
                DayMark.unpaid => 'This day is not paid',
                _ => 'Uses 1 of their leave days',
              },
              onTap: () => Navigator.of(sheet).pop(m),
              trailing: m == now
                  ? const Icon(Icons.check_circle_rounded, color: AppColors.blue)
                  : null),
        ]),
      ),
    );
    if (mark != null && mounted) {
      setState(() => mark == SampleScope.of(context).markOn(_ago, s.key)
          ? _new.remove(s.key)
          : _new[s.key] = mark);
    }
  }

  static IconData _icon(DayMark m) => switch (m) {
        DayMark.present => Icons.check_rounded,
        DayMark.holiday => Icons.celebration_outlined,
        DayMark.sick => Icons.healing_rounded,
        DayMark.unpaid => Icons.money_off_rounded,
        _ => Icons.beach_access_outlined,
      };
  static Tone _tone(DayMark? m) => switch (m) {
        null => Tone.grey,
        DayMark.present => Tone.green,
        DayMark.unpaid => Tone.red,
        _ => Tone.blue,
      };

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    final day = SampleModel.inDays(-_ago), staff = model.team;
    final off = SampleModel.isDayOff(day);
    DayMark? markOf(Staff s) => _new[s.key] ?? model.markOn(_ago, s.key);
    final query = _search.text.trim().toLowerCase();
    final shown = staff
        .where((s) => '${s.name} ${s.job} ${s.place}'.toLowerCase().contains(query))
        .toList();
    final marked = staff.where((s) => markOf(s) != null).length;
    final left = shown.where((s) => markOf(s) == null).toList();
    return CompactPage(
      title: 'Attendance',
      subtitle: _ago == 0 ? 'Today' : _ago == 1 ? 'Yesterday' : '$_ago days ago',
      onHelp: () => openHelp(context),
      footer: _new.isEmpty
          ? null
          : PrimaryButton(
              'Save ${_new.length} ${_new.length == 1 ? 'mark' : 'marks'}',
              icon: Icons.check_rounded,
              onPressed: () async {
                final n = _new.length;
                if (!await saved(context, model.saveMarks(_ago, {..._new})) ||
                    !context.mounted) {
                  return;
                }
                setState(_new.clear);
                showNote(context, n == 1 ? '1 mark saved' : '$n marks saved');
              }),
      children: [
        BlobCard(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton(
                  tooltip: 'Day before',
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  onPressed: _ago >= 30 ? null : () => _move(1),
                  icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                  child: Text(longDate(day),
                      textAlign: TextAlign.center,
                      style: AppText.title.copyWith(color: Colors.white))),
              IconButton(
                  tooltip: 'Day after',
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  onPressed: _ago == 0 ? null : () => _move(-1),
                  icon: const Icon(Icons.chevron_right_rounded)),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (off)
                  Text('Sunday is the weekly off. There is nothing to mark.',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(color: Colors.white))
                else ...[
                  Text.rich(TextSpan(
                      text: '$marked of ${staff.length}',
                      style: AppText.display.copyWith(color: Colors.white),
                      children: [
                        TextSpan(text: ' marked',
                            style: AppText.title.copyWith(color: Colors.white)),
                      ])),
                  const SizedBox(height: 8),
                  ProgressLine(value: share(marked, staff.length),
                      color: AppColors.marigold, track: Colors.white30),
                  if (left.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.marigold,
                            foregroundColor: AppColors.ink),
                        onPressed: () => setState(() {
                              for (final s in left) {
                                _new[s.key] = DayMark.present;
                              }
                            }),
                        icon: const Icon(Icons.done_all_rounded, size: 20),
                        label: Text(left.length == 1
                            ? 'Mark the last one present'
                            : 'Mark the other ${left.length} present')),
                  ],
                ],
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: AppText.body.copyWith(color: AppColors.ink),
            decoration: const InputDecoration(
                hintText: 'Find a person',
                prefixIcon: Icon(Icons.search_rounded))),
        if (shown.isEmpty)
          const Padding(
              padding: EdgeInsets.all(32),
              child: Text('Nobody by that name',
                  textAlign: TextAlign.center, style: AppText.section)),
        if (!off)
          for (final place in {for (final s in shown) s.place}) ...[
            GroupTitle(place),
            RowGroup(indent: 66, children: [
              for (final s in shown.where((s) => s.place == place))
                _person(s, markOf(s)),
            ]),
          ],
      ],
    );
  }

  Widget _person(Staff s, DayMark? mark) {
    final fresh = _new.containsKey(s.key), tone = _tone(mark);
    return CompactRow(
      leading: Monogram(s.name, size: 40),
      title: s.name,
      text: fresh ? 'Not saved yet' : s.job,
      textColor: fresh ? AppColors.amberText : null,
      onTap: () => _choose(s, mark),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
          decoration: BoxDecoration(
              color: tone.bg, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
                child: Text(mark?.label ?? 'Mark',
                    style: AppText.meta.copyWith(
                        color: tone.fg, fontWeight: FontWeight.w600))),
            Icon(Icons.expand_more_rounded, size: 18, color: tone.fg),
          ]),
        ),
      ));
  }
}
