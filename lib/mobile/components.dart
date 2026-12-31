import 'package:flutter/material.dart';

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
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: barShadow),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Row(children: [
                for (final (i, item) in items.indexed) Expanded(child: _tab(i, item)),
              ]),
            ),
          ),
        ),
      );

  Widget _tab(int i, NavItem item) {
    final on = i == index;
    final color = on ? AppColors.ink : AppColors.inkMuted;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(21),
        onTap: () => onTap(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFE9ECF0) : const Color(0x00E9ECF0),
            borderRadius: BorderRadius.circular(21)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Badge(
              isLabelVisible: item.count > 0,
              backgroundColor: AppColors.amber,
              textColor: AppColors.ink,
              label: Text('${item.count}'),
              child: Icon(item.icon,
                  size: 23, color: color)),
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

/// The second choice on a page, under or next to the main button.
class QuietButton extends StatelessWidget {
  const QuietButton(this.label, this.onPressed, {super.key});
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) =>
      OutlinedButton(onPressed: onPressed, child: Text(label));
}
