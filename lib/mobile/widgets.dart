import 'package:flutter/material.dart';

import 'theme.dart';

/// White floating card, as on the website's phone layout.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = Colors.white,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(color: AppColors.line),
          boxShadow: cardShadow),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(cardRadius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// The plain page behind the cards.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Material(color: AppColors.canvas, child: SizedBox.expand(child: child));
}

enum Tone { amber, blue, green, red, grey }

extension ToneColors on Tone {
  Color get bg => switch (this) {
        Tone.amber => AppColors.amberSoft,
        Tone.blue => AppColors.blueSoft,
        Tone.green => AppColors.greenSoft,
        Tone.red => AppColors.redSoft,
        Tone.grey => AppColors.wash,
      };
  Color get fg => switch (this) {
        Tone.amber => AppColors.amberText,
        Tone.blue => const Color(0xFF1D4ED8),
        Tone.green => AppColors.green,
        Tone.red => AppColors.red,
        Tone.grey => AppColors.ink,
      };
}

/// Status is always colour + icon + words, never colour alone.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, required this.icon, required this.tone});
  final String label;
  final IconData icon;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: tone.bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: tone.fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label,
                style: AppText.meta.copyWith(
                    color: tone.fg, fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone = Tone.blue, this.size = 44});
  final IconData icon;
  final Tone tone;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tone.bg, borderRadius: BorderRadius.circular(size * .32)),
        child: Icon(icon, size: size * .5, color: tone.fg),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.count});
  final String text;
  final int? count;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
        child: Row(children: [
          Flexible(child: Text(text, style: AppText.section)),
          if (count != null && count! > 0) ...[
            const SizedBox(width: 8),
            CountBadge(count!),
          ],
        ]),
      );
}

/// The black "this many wait on you" mark.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.black, borderRadius: BorderRadius.circular(99)),
        child: Text('$count',
            textScaler: TextScaler.noScaling,
            style: AppText.meta.copyWith(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, height: 1)),
      );
}

class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.value,
    this.color = AppColors.blue,
    this.track = AppColors.line,
  });
  final double value;
  final Color color, track;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: 6,
          color: color,
          backgroundColor: track),
      );
}

/// A four-pointed star in the shape of the Anugat star on the website.
class AnugatStar extends StatelessWidget {
  const AnugatStar({super.key, required this.size, this.color, this.gradient});
  final double size;
  final Color? color;
  final Gradient? gradient;
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size),
      painter: _StarPainter(color ?? Colors.white, gradient));
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color, this.gradient);
  final Color color;
  final Gradient? gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, c = w / 2;
    const pull = .10; // how far each side curves in towards the middle
    final p = Path()..moveTo(c, 0);
    p.cubicTo(c + w * pull * .5, c - w * pull * 1.6, c + w * pull * 1.6,
        c - w * pull * .5, w, c);
    p.cubicTo(c + w * pull * 1.6, c + w * pull * .5, c + w * pull * .5,
        c + w * pull * 1.6, c, w);
    p.cubicTo(c - w * pull * .5, c + w * pull * 1.6, c - w * pull * 1.6,
        c + w * pull * .5, 0, c);
    p.cubicTo(c - w * pull * 1.6, c - w * pull * .5, c - w * pull * .5,
        c - w * pull * 1.6, c, 0);
    final paint = Paint()..color = color;
    if (gradient != null) {
      paint.shader = gradient!.createShader(Offset.zero & size);
    }
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.gradient != gradient;
}

/// Waits for a save. When it did not work, says why.
Future<bool> saved(BuildContext context, Future<String?> work) async {
  final wrong = await work;
  if (wrong != null && context.mounted) showNote(context, wrong);
  return wrong == null;
}

void showNote(BuildContext context, String text,
    {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction!),
    ));
}

/// Tiny capitals over a number or a group.
class Overline extends StatelessWidget {
  const Overline(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      semanticsLabel: text, style: AppText.over.copyWith(color: color));
}
