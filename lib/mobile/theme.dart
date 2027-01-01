import 'package:flutter/material.dart';

/// Dark plum on warm paper. Colour comes in whole tiles, see `blobs.dart`.
abstract final class AppColors {
  static const black = Color(0xFF1B1626);
  static const night = Color(0xFF1B1626);
  static const ink = Color(0xFF1B1626);
  static const inkSoft = Color(0xFF4B4457);
  static const inkMuted = Color(0xFF696277);
  static const line = Color(0xFFE6E0D4);
  static const wash = Color(0xFFF4F0E7);
  static const canvas = Color(0xFFFDFBF6);

  static const marigold = Color(0xFFFFC53D);
  static const amber = Color(0xFFF0A11F);
  static const amberSoft = Color(0xFFFFEDC9);
  static const amberText = Color(0xFF7A4A00);
  static const blue = Color(0xFF2B43D6);
  static const blueSoft = Color(0xFFE2E8FF);
  static const sky = Color(0xFFAEBCFF);
  static const green = Color(0xFF14724F);
  static const greenSoft = Color(0xFFDCF3E6);
  static const red = Color(0xFFB3261E);
  static const redSoft = Color(0xFFFDE3DF);
}

/// The type scale: Gabarito for titles and numbers, Figtree for the rest.
/// Screens pick one of these and never invent a size.
abstract final class AppText {
  static const _f = 'Figtree', _d = 'Gabarito', _back = ['Figtree'];
  static const display = TextStyle(
    fontFamily: _d, fontFamilyFallback: _back, fontSize: 32, height: 1.1,
    letterSpacing: -.6, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const pageTitle = TextStyle(
    fontFamily: _d, fontFamilyFallback: _back, fontSize: 26, height: 1.12,
    letterSpacing: -.5, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const section = TextStyle(
    fontFamily: _d, fontFamilyFallback: _back, fontSize: 18, height: 1.2,
    letterSpacing: -.3, fontWeight: FontWeight.w700, color: AppColors.ink);
  static const title = TextStyle(
    fontFamily: _f, fontSize: 15.5, height: 1.3, letterSpacing: -.1,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  /// The first line of a compact row.
  static const row = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.25, letterSpacing: -.1,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  static const body = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.4,
    fontWeight: FontWeight.w400, color: AppColors.inkSoft);
  static const meta = TextStyle(
    fontFamily: _f, fontSize: 13, height: 1.3,
    fontWeight: FontWeight.w500, color: AppColors.inkMuted);
  /// The small name over a number. Use through [Overline].
  static const over = TextStyle(
    fontFamily: _f, fontSize: 12.5, height: 1.3,
    fontWeight: FontWeight.w600, color: AppColors.inkMuted);
  static const button = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.2, fontWeight: FontWeight.w700);
}

/// Cards lie flat on the paper. The outline is enough.
const cardShadow = <BoxShadow>[];
const cardRadius = 22.0;

ThemeData buildMobileTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.black,
    primary: AppColors.black,
    secondary: AppColors.amber,
    surface: Colors.white,
    error: AppColors.red,
  );
  const shape = StadiumBorder();
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Figtree',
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
        side: const BorderSide(color: Color(0xFFCFC7B8), width: 1.5),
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
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFCFC7B8), width: 1.5)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFCFC7B8), width: 1.5)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.black, width: 2)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.black,
      actionTextColor: AppColors.marigold,
      contentTextStyle: AppText.body.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
  );
}
