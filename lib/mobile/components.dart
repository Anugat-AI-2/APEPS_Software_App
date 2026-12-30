import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'widgets.dart';

/// A tab: a bold navy header with the first card resting on its edge.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.header, required this.children});
  final Widget header;
  final List<Widget> children;

  static const _overlap = 40.0;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NavyPanel(
              padding: EdgeInsets.fromLTRB(20,
                  MediaQuery.paddingOf(context).top + 14, 12, _overlap + 20),
              child: header),
            Transform.translate(
              offset: const Offset(0, -_overlap),
              child: Padding(
                // Room for the floating bar.
                padding: EdgeInsets.fromLTRB(
                    16, 0, 16, MediaQuery.paddingOf(context).bottom + 8),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children)),
            ),
          ]),
        ),
      );
}

/// Navy with the Anugat star, rounded at the bottom.
class NavyPanel extends StatelessWidget {
  const NavyPanel({super.key, required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF081725), AppColors.navy, Color(0xFF1B4468)]),
        ),
        child: Stack(children: [
          Positioned(
            right: -90,
            top: -60,
            child: AnugatStar(
                size: 300, color: AppColors.sky.withValues(alpha: .10))),
          Padding(
              padding: padding,
              child: SizedBox(width: double.infinity, child: child)),
        ]),
      );
}

/// Title row on the navy header, with Help always in the same corner.
class HeaderRow extends StatelessWidget {
  const HeaderRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onHelp,
    this.leading,
    this.helpKey,
  });
  final String title, subtitle;
  final VoidCallback onHelp;
  final Widget? leading;
  final Key? helpKey;
  @override
  Widget build(BuildContext context) => Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: (leading == null ? AppText.display : AppText.section)
                    .copyWith(color: Colors.white)),
            Text(subtitle,
                style: AppText.body.copyWith(color: AppColors.onNavySoft)),
          ]),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          key: helpKey,
          style: TextButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: .13),
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 14)),
          onPressed: onHelp,
          icon: const Icon(Icons.help_outline_rounded, size: 20),
          label: const Text('Help')),
      ]);
}

/// The main button on a screen or card.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label,
      {super.key, required this.onPressed, this.icon, this.amber = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool amber;
  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final fg = amber ? AppColors.ink : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (on)
            BoxShadow(
              color: (amber ? AppColors.amber : AppColors.navy)
                  .withValues(alpha: .32),
              blurRadius: 18,
              spreadRadius: -6,
              offset: const Offset(0, 10)),
        ]),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: amber ? AppColors.amber : AppColors.navy,
          foregroundColor: fg,
          disabledBackgroundColor: const Color(0xFFD5DBE4),
          disabledForegroundColor: AppColors.inkSoft,
          minimumSize: const Size.fromHeight(58),
          padding: const EdgeInsets.fromLTRB(20, 8, 9, 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
        onPressed: onPressed,
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 12)],
          Expanded(child: Text(label, style: AppText.button.copyWith(fontSize: 16))),
          if (on)
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: fg.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.arrow_forward_rounded, size: 20)),
        ]),
      ),
    );
  }
}

/// Two letters on a colour that stays the same for the same customer.
class Monogram extends StatelessWidget {
  const Monogram(this.name, {super.key, this.size = 50});
  final String name;
  final double size;
  static const _pairs = [
    [Color(0xFF2F8FE0), Color(0xFF155A9C)],
    [Color(0xFF1FA08C), Color(0xFF0E6659)],
    [Color(0xFFE5794B), Color(0xFFAF4A22)],
    [Color(0xFF7D6BD6), Color(0xFF4F3FA3)],
    [Color(0xFFCF5F86), Color(0xFF933556)],
  ];
  @override
  Widget build(BuildContext context) {
    final pair = _pairs[name.codeUnits.fold(0, (a, b) => a + b) % _pairs.length];
    final letters = name.split(' ').take(2).map((w) => w[0]).join();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .34),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: pair)),
        child: Text(letters,
            textScaler: TextScaler.noScaling,
            style: AppText.section.copyWith(
                color: Colors.white, fontSize: size * .36, height: 1)),
      ),
    );
  }
}

class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.value,
    required this.size,
    required this.color,
    required this.track,
    required this.child,
    this.stroke = 11,
  });
  final double value, size, stroke;
  final Color color, track;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, inner) => CustomPaint(
            painter: _RingPainter(v, stroke, color, track), child: inner),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(stroke + 5),
              child: FittedBox(fit: BoxFit.scaleDown, child: child)),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke, this.color, this.track);
  final double value, stroke;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(box, 0, math.pi * 2, false, p);
    if (value > 0) {
      canvas.drawArc(
          box, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// Drawn stand-in for the map; the finished app shows the real one.
class MapStrip extends StatelessWidget {
  const MapStrip({super.key, this.height = 118});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: CustomPaint(
          size: Size(double.infinity, height), painter: _MapPainter()));
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFE3ECF3));
    final w = s.width, h = s.height;
    canvas.drawOval(Rect.fromLTWH(w * .62, -h * .5, w * .5, h * .95),
        Paint()..color = const Color(0xFFCDE6D3));
    canvas.drawPath(
      Path()
        ..moveTo(-10, h * .95)
        ..cubicTo(w * .2, h * .6, w * .3, h * 1.1, w * .55, h * 1.05),
      Paint()
        ..color = const Color(0xFFB5D9F3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22);
    final road = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    for (var i = -1; i < 7; i++) {
      canvas.drawLine(Offset(w * i * .19, 0), Offset(w * (i * .19 + .12), h), road);
    }
    for (final y in [.22, .55, .86]) {
      canvas.drawLine(Offset(0, h * y), Offset(w, h * (y - .12)), road);
    }
    final from = Offset(w * .14, h * .7), to = Offset(w * .78, h * .5);
    final route = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(w * .32, h * .15, w * .5, h * 1.02, to.dx, to.dy);
    canvas.drawPath(
      route,
      Paint()
        ..color = AppColors.blue
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5);
    canvas.drawCircle(from, 10, Paint()..color = Colors.white);
    canvas.drawCircle(from, 6, Paint()..color = AppColors.blue);
    canvas.drawOval(
        Rect.fromCenter(center: to, width: 18, height: 6),
        Paint()..color = const Color(0x40000000));
    final head = to - const Offset(0, 27);
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy)
        ..quadraticBezierTo(to.dx - 16, to.dy - 14, to.dx - 16, head.dy)
        ..arcToPoint(Offset(to.dx + 16, head.dy),
            radius: const Radius.circular(16))
        ..quadraticBezierTo(to.dx + 16, to.dy - 14, to.dx, to.dy),
      Paint()..color = AppColors.amber);
    canvas.drawCircle(head, 6.5, Paint()..color = AppColors.navy);
  }

  @override
  bool shouldRepaint(_MapPainter old) => false;
}

class NavItem {
  const NavItem(this.icon, this.label, {this.count = 0});
  final IconData icon;
  final String label;
  final int count;
}

/// The floating bar. Every tab keeps its word, not only the open one.
class FloatingBar extends StatelessWidget {
  const FloatingBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: barShadow),
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Row(children: [
                for (final (i, item) in items.indexed) Expanded(child: _tab(i, item)),
              ]),
            ),
          ),
        ),
      );

  Widget _tab(int i, NavItem item) {
    final on = i == index;
    final color = on ? Colors.white : AppColors.inkMuted;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(21),
        onTap: () => onTap(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: on ? AppColors.navy : AppColors.navy.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(21)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Badge(
              isLabelVisible: item.count > 0,
              backgroundColor: AppColors.amber,
              textColor: AppColors.ink,
              label: Text('${item.count}'),
              child: Icon(item.icon,
                  size: 24, color: on ? AppColors.amber : color)),
            const SizedBox(height: 3),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label,
                    style: AppText.meta.copyWith(
                        color: color,
                        height: 1.2,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w600))),
            ),
          ]),
        ),
      ),
    );
  }
}
