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
          borderRadius: BorderRadius.circular(20), boxShadow: cardShadow),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// Soft grey page behind the cards.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.pageTop, AppColors.pageBottom]),
        ),
        child: child,
      );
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
        Tone.blue => const Color(0xFF12558F),
        Tone.green => AppColors.green,
        Tone.red => AppColors.red,
        Tone.grey => AppColors.inkSoft,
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
        child: Icon(icon, size: size * .52, color: tone.fg),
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

/// The amber "this many wait on you" mark.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.amber, borderRadius: BorderRadius.circular(99)),
        child: Text('$count',
            textScaler: TextScaler.noScaling,
            style: AppText.meta.copyWith(
                color: AppColors.ink, fontWeight: FontWeight.w700, height: 1)),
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
          minHeight: 8,
          color: color,
          backgroundColor: track),
      );
}

/// Page title row used by every tab, with the Help button always in the same
/// corner so a stuck person never has to hunt for it.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.subtitle, this.onHelp});
  final String title;
  final String? subtitle;
  final VoidCallback? onHelp;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 0, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.pageTitle),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: AppText.body),
              ],
            ]),
          ),
          if (onHelp != null) HelpButton(onPressed: onHelp!),
        ]),
      );
}

class HelpButton extends StatelessWidget {
  const HelpButton({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.help_outline_rounded, size: 20),
        label: const Text('Help'),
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

/// The dark card from the website's hero, with the faint star behind it.
class NightCard extends StatelessWidget {
  const NightCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B0B0C), Color(0xFF14202F), AppColors.navy]),
          boxShadow: barShadow,
        ),
        child: Stack(children: [
          Positioned(
            right: -60,
            top: -50,
            child: AnugatStar(
                size: 230, color: AppColors.sky.withValues(alpha: .13)),
          ),
          Padding(padding: const EdgeInsets.all(20), child: child),
        ]),
      );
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
