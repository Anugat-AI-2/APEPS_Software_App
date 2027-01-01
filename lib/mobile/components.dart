import 'package:flutter/material.dart';

import 'blobs.dart';
import 'theme.dart';

/// The main button on a screen or card.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label,
      {super.key, required this.onPressed, this.icon, this.amber = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool amber;
  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: amber ? AppColors.marigold : AppColors.black,
          foregroundColor: amber ? AppColors.ink : Colors.white,
          disabledBackgroundColor: const Color(0xFFE9E3D7),
          disabledForegroundColor: AppColors.inkSoft,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: const StadiumBorder()),
        onPressed: onPressed,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ]),
      );
}

/// Two letters on a colour that stays the same for the same customer.
class Monogram extends StatelessWidget {
  const Monogram(this.name, {super.key, this.size = 50});
  final String name;
  final double size;
  static const _pairs = [
    (Color(0xFFE0E6FF), Color(0xFF2B43D6)),
    (Color(0xFFD9F0E4), Color(0xFF0C6B4E)),
    (Color(0xFFFDE2D7), Color(0xFFA53615)),
    (Color(0xFFECE1FB), Color(0xFF5A2F8F)),
    (Color(0xFFFBE7C8), Color(0xFF7D1D38)),
  ];
  @override
  Widget build(BuildContext context) {
    final (back, front) = _pairs[name.codeUnits.fold(0, (a, b) => a + b) % _pairs.length];
    // "TEST – Mishra": a dash is not a name.
    final words = name.split(' ').where((w) => w.contains(RegExp(r'^[^\W_]')));
    final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .32), color: back),
        child: Text(letters,
            textScaler: TextScaler.noScaling,
            style: AppText.section.copyWith(
                color: front, fontSize: size * .35, height: 1)),
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.label, {this.line, this.count = 0});
  final IconData icon;

  /// The same picture as an outline, while the tab is not open.
  final IconData? line;
  final String label;
  final int count;
}

/// The bar at the bottom. Every tab keeps its word, not only the open one.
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
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
            child: Row(children: [
              for (final (i, item) in items.indexed) Expanded(child: _tab(i, item, Hue.of(context))),
            ]),
          ),
        ),
      );

  Widget _tab(int i, NavItem item, Hue hue) {
    final on = i == index;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap(i),
        child: SizedBox(
          height: 52,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Badge(
              isLabelVisible: item.count > 0,
              backgroundColor: AppColors.red,
              label: Text('${item.count}'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 52,
                height: 28,
                decoration: BoxDecoration(
                    color: on ? hue.soft : hue.soft.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(14)),
                child: Icon(on ? item.icon : item.line ?? item.icon,
                    size: 20, color: on ? hue.main : AppColors.inkMuted)),
            ),
            const SizedBox(height: 3),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label,
                    style: AppText.meta.copyWith(
                        fontSize: 12,
                        color: on ? AppColors.ink : AppColors.inkMuted,
                        height: 1.2,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600))),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The second choice on a page, under or next to the main button.
class QuietButton extends StatelessWidget {
  const QuietButton(this.label, this.onPressed, {super.key});
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) =>
      OutlinedButton(onPressed: onPressed, child: Text(label));
}
