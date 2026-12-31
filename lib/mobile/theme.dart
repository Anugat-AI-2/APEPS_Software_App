import 'package:flutter/material.dart';

/// Black on almost white. Colour is kept for what needs attention.
abstract final class AppColors {
  static const black = Color(0xFF0A0A0B);
  static const night = Color(0xFF0B0B0C);
  static const ink = Color(0xFF0F1115);
  static const inkSoft = Color(0xFF3F4652);
  static const inkMuted = Color(0xFF69707D);
  static const line = Color(0xFFE6EBF2);
  static const wash = Color(0xFFF1F4F8);
  static const canvas = Color(0xFFF9FBFD);

  /// The one dark card on a page.
  static const slate = Color(0xFF1E293B);
  static const slateDeep = Color(0xFF0F172A);

  static const amber = Color(0xFFF59E0B);
  static const amberSoft = Color(0xFFFEF3DD);
  static const amberText = Color(0xFF7A4B06);
  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEAF1FF);
  static const sky = Color(0xFF7DB7FF);
  static const green = Color(0xFF0B7A55);
  static const greenSoft = Color(0xFFE5F6EF);
  static const red = Color(0xFFD0252F);
  static const redSoft = Color(0xFFFDEBEC);
}

/// The type scale: small and heavy, so a page holds a lot and still has a
/// clear order. Screens pick one of these and never invent a size.
abstract final class AppText {
  static const _f = 'Inter';
  static const display = TextStyle(
    fontFamily: _f, fontSize: 30, height: 1.1, letterSpacing: -1,
    fontWeight: FontWeight.w900, color: AppColors.ink);
  static const pageTitle = TextStyle(
    fontFamily: _f, fontSize: 23, height: 1.2, letterSpacing: -.6,
    fontWeight: FontWeight.w800, color: AppColors.ink);
  static const section = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.3, letterSpacing: -.2,
    fontWeight: FontWeight.w800, color: AppColors.ink);
  static const title = TextStyle(
    fontFamily: _f, fontSize: 14.5, height: 1.3, letterSpacing: -.15,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  /// The first line of a compact row.
  static const row = TextStyle(
    fontFamily: _f, fontSize: 14, height: 1.3, letterSpacing: -.15,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  static const body = TextStyle(
    fontFamily: _f, fontSize: 14, height: 1.4, letterSpacing: -.05,
    fontWeight: FontWeight.w400, color: AppColors.inkSoft);
  static const meta = TextStyle(
    fontFamily: _f, fontSize: 12, height: 1.35,
    fontWeight: FontWeight.w500, color: AppColors.inkMuted);
  /// The tiny capitals over a number. Use through [Overline].
  static const over = TextStyle(
    fontFamily: _f, fontSize: 10, height: 1.3, letterSpacing: .5,
    fontWeight: FontWeight.w800, color: AppColors.inkMuted);
  static const button = TextStyle(
    fontFamily: _f, fontSize: 14, height: 1.2, letterSpacing: -.1,
    fontWeight: FontWeight.w700);
}

/// A thin outline does most of the work, the lift is only a hint.
const cardShadow = [
  BoxShadow(color: Color(0x08101828), blurRadius: 12, offset: Offset(0, 4)),
];
const cardRadius = 20.0;

/// The dark card, and the orange one for a goal that is reached.
BoxDecoration heroCard({bool reached = false}) => BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: reached
              ? const [Color(0xFFDD5A0B), Color(0xFFB93A06)]
              : const [AppColors.slate, AppColors.slateDeep]),
      boxShadow: const [
        BoxShadow(color: Color(0x260F172A), blurRadius: 16, offset: Offset(0, 8)),
      ]);

ThemeData buildMobileTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.black,
    primary: AppColors.black,
    secondary: AppColors.amber,
    surface: Colors.white,
    error: AppColors.red,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: AppColors.canvas,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: AppText.button,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        foregroundColor: AppColors.black,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFD9DFE8), width: 1.2),
        textStyle: AppText.button,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.black,
        textStyle: AppText.button,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: AppText.body.copyWith(color: AppColors.inkMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.black, width: 1.5)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.black,
      actionTextColor: AppColors.amber,
      contentTextStyle: AppText.body.copyWith(color: Colors.white),
      shape: shape,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
  );
}
