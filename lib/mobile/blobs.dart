import 'package:flutter/material.dart';

import 'roles.dart';
import 'sample_data.dart';
import 'theme.dart';
import 'widgets.dart';

/// The colours of one job, so everybody knows their own app at a glance.
class Hue {
  const Hue(this.main, this.deep, this.soft);
  final Color main, deep, soft;

  static const _blue = Hue(Color(0xFF2B43D6), Color(0xFF152173), Color(0xFFE0E6FF));
  static const _green = Hue(Color(0xFF0C6B4E), Color(0xFF06402F), Color(0xFFD9F0E4));
  static const _purple = Hue(Color(0xFF5A2F8F), Color(0xFF371A5C), Color(0xFFECE1FB));
  static const _wine = Hue(Color(0xFF7D1D38), Color(0xFF4C0E20), Color(0xFFFBE3E8));
  static const _rust = Hue(Color(0xFFB53D1B), Color(0xFF6E200A), Color(0xFFFDE2D7));
  static const _navy = Hue(Color(0xFF1A3263), Color(0xFF0C1A38), Color(0xFFDFE6F3));

  static Hue of(BuildContext context) => switch (SampleScope.of(context).role) {
        AppRole.salesManager || AppRole.staff => _blue,
        AppRole.finance || AppRole.financeStaff => _green,
        AppRole.hr => _purple,
        AppRole.gmSales => _wine,
        AppRole.coordinator || AppRole.admin => _rust,
        AppRole.ceo => _navy,
      };
}

/// A card in two colours that meet in a soft curve. [tone] picks the colours
/// and the curve; 0 is the colour of the role.
class BlobCard extends StatelessWidget {
  const BlobCard({
    super.key,
    this.tone = 0,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    required this.child,
  });
  final int tone;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Widget child;

  static const _pairs = [
    (AppColors.marigold, Color(0xFFFFE08C)),
    (AppColors.black, Color(0xFF3B3150)),
    (Color(0xFFBFE3D0), Color(0xFFE4F6EC)),
    (Color(0xFFF79A5C), Color(0xFFFFC29A)),
    (Color(0xFFCDC1EE), Color(0xFFECE1FB)),
  ];

  /// What can be read on [tone].
  static Color ink(int tone) => tone % 6 == 0 || tone % 6 == 2 ? Colors.white : AppColors.ink;

  @override
  Widget build(BuildContext context) {
    final hue = Hue.of(context);
    final (back, blob) = tone % 6 == 0 ? (hue.main, hue.deep) : _pairs[tone % 6 - 1];
    return Material(
      color: back,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _Blob(blob, tone % 3),
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class _Blob extends CustomPainter {
  const _Blob(this.color, this.shape);
  final Color color;
  final int shape;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, path = Path();
    switch (shape) {
      case 0: // rises from the bottom to the top corner
        path
          ..moveTo(w * .42, h * 1.1)
          ..cubicTo(w * .3, h * .62, w * .72, h * .72, w * .66, h * .38)
          ..cubicTo(w * .6, h * .1, w * .85, -h * .1, w * 1.1, -h * .1)
          ..lineTo(w * 1.1, h * 1.1);
      case 1: // a wave along the bottom
        path
          ..moveTo(-w * .1, h * .55)
          ..cubicTo(w * .2, h * .4, w * .3, h * .9, w * .62, h * .72)
          ..cubicTo(w * .85, h * .58, w * .9, h * .8, w * 1.1, h * .62)
          ..lineTo(w * 1.1, h * 1.1)
          ..lineTo(-w * .1, h * 1.1);
      default: // a round hill in the corner
        path.addOval(Rect.fromCircle(center: Offset(w * .9, h * .95), radius: w * .42));
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Blob old) => old.color != color || old.shape != shape;
}

/// The brush stroke under a page title.
class Swash extends StatelessWidget {
  const Swash({super.key});
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(54, 8), painter: _SwashPainter());
}

class _SwashPainter extends CustomPainter {
  const _SwashPainter();
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
      Path()
        ..moveTo(2, s.height * .7)
        ..cubicTo(s.width * .3, 0, s.width * .55, 0, s.width * .62, s.height * .5)
        ..cubicTo(s.width * .7, s.height, s.width * .85, s.height * .6, s.width - 2, s.height * .3),
      Paint()
        ..color = AppColors.marigold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round);
  @override
  bool shouldRepaint(_SwashPainter old) => false;
}

/// A way to another page: white circle, name, and what is there.
class BlobTile extends StatelessWidget {
  const BlobTile(this.icon, this.title, this.text,
      {super.key, required this.tone, required this.onTap});
  final IconData icon;
  final String title, text;
  final int tone;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final ink = BlobCard.ink(tone);
    return BlobCard(
      tone: tone,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: AppColors.ink)),
            const SizedBox(height: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.section.copyWith(color: ink, fontSize: 16.5)),
              Text(text, style: AppText.meta.copyWith(color: ink, height: 1.2)),
            ]),
          ]),
    );
  }
}

/// Tiles two to a line, each pair as tall as its taller one.
class BlobTiles extends StatelessWidget {
  const BlobTiles(this.tiles, {super.key});
  final List<Widget> tiles;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
            ]),
          ),
        ],
      ]);
}

/// The first thing to read on a page: one large answer in two colours, then
/// how far along it is and the smaller numbers next to it.
class HeroCard extends StatelessWidget {
  const HeroCard(
    this.over,
    this.value, {
    super.key,
    this.tone = 0,
    this.note = '',
    this.icon,
    this.leading,
    this.part,
    this.goals = const [],
    this.facts = const [],
    this.below,
  });

  /// The small name above the answer. Empty shows none.
  final String over;
  final String value, note;
  final int tone;
  final IconData? icon;
  final Widget? leading, below;

  /// Between 0 and 1. Null shows no bar.
  final double? part;

  /// Name, done and goal; each gets its own bar.
  final List<(String, num, num)> goals;

  /// Number and what it counts, side by side.
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final ink = BlobCard.ink(tone), dark = ink == Colors.white;
    final small = AppText.meta.copyWith(color: ink);
    Widget bar(double v) => ProgressLine(
        value: v,
        color: dark ? AppColors.marigold : ink,
        track: ink.withValues(alpha: dark ? .28 : .18));
    return BlobCard(
      tone: tone,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (leading case final picture?) ...[picture, const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (over.isNotEmpty) Overline(over, color: ink),
              if (value.isNotEmpty)
                Text(value,
                    style: (leading == null ? AppText.display : AppText.pageTitle)
                        .copyWith(color: ink)),
              if (note.isNotEmpty) Text(note, style: small),
            ]),
          ),
          if (icon case final picture?) ...[
            const SizedBox(width: 10),
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(picture, size: 22, color: AppColors.ink)),
          ],
        ]),
        if (part case final v?) ...[const SizedBox(height: 10), bar(v)],
        for (final (name, done, goal) in goals) ...[
          SizedBox(height: name == goals.first.$1 && over.isEmpty && value.isEmpty ? 0 : 10),
          Row(children: [
            Expanded(child: Text(name, style: small)),
            Text(goal == 0 ? '$done, no target' : '$done of $goal',
                style: AppText.section.copyWith(color: ink)),
          ]),
          const SizedBox(height: 5),
          bar(goal == 0 ? 0 : done / goal),
        ],
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (number, name) in facts)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(number, style: AppText.section.copyWith(color: ink)),
                    Text(name, style: small),
                  ]),
                ),
              ),
          ]),
        ],
        if (below case final more?) ...[const SizedBox(height: 12), more],
      ]),
    );
  }
}
