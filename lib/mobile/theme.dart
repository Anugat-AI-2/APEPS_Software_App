import 'package:flutter/material.dart';

/// Colours, taken from the website's `globals.css` and `phone-feel.css`.
abstract final class AppColors {
  static const navy = Color(0xFF0D2337);
  static const night = Color(0xFF0B0B0C);
  static const ink = Color(0xFF161D2B);
  static const inkSoft = Color(0xFF414A5E);
  static const inkMuted = Color(0xFF5F6779);
  static const line = Color(0xFFE4E8EF);
  static const wash = Color(0xFFF1F4F7);
  static const canvas = Color(0xFFF5F5F2);
  static const pageTop = Color(0xFFF4F6F9);
  static const pageBottom = Color(0xFFE7EBF0);

  /// Quiet text on navy.
  static const onNavySoft = Color(0xFFC3D0DE);

  static const amber = Color(0xFFF5A524);
  static const amberSoft = Color(0xFFFEF0D8);
  static const amberText = Color(0xFF7A5206);
  static const blue = Color(0xFF1A72C2);
  static const blueSoft = Color(0xFFE6F1FD);
  static const sky = Color(0xFF64B7FF);
  static const green = Color(0xFF157F4E);
  static const greenSoft = Color(0xFFE6F5EC);
  static const red = Color(0xFFC42B3A);
  static const redSoft = Color(0xFFFDE8EA);
}

/// The type scale. The website's phone sizes, one step larger so they can be
/// read outdoors. Screens pick one of these and never invent a size.
abstract final class AppText {
  static const _f = 'Figtree';
  static const display = TextStyle(
    fontFamily: _f, fontSize: 28, height: 1.15, letterSpacing: -0.7,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  static const pageTitle = TextStyle(
    fontFamily: _f, fontSize: 24, height: 1.2, letterSpacing: -0.5,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  static const section = TextStyle(
    fontFamily: _f, fontSize: 17, height: 1.3, letterSpacing: -0.2,
    fontWeight: FontWeight.w700, color: AppColors.ink);
  static const title = TextStyle(
    fontFamily: _f, fontSize: 16, height: 1.3, letterSpacing: -0.1,
    fontWeight: FontWeight.w600, color: AppColors.ink);
  /// The first line of a compact row.
  static const row = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.3, letterSpacing: -0.1,
    fontWeight: FontWeight.w600, color: AppColors.ink);
  static const body = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.45,
    fontWeight: FontWeight.w400, color: AppColors.inkSoft);
  static const meta = TextStyle(
    fontFamily: _f, fontSize: 13, height: 1.4,
    fontWeight: FontWeight.w500, color: AppColors.inkMuted);
  static const button = TextStyle(
    fontFamily: _f, fontSize: 15, height: 1.2, fontWeight: FontWeight.w600);
}

/// Low lift for cards, high lift for bars and sheets (navy tinted, as on web).
const cardShadow = [
  BoxShadow(color: Color(0x0D0D2337), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(
    color: Color(0x240D2337), blurRadius: 24, spreadRadius: -12,
    offset: Offset(0, 14)),
];
const barShadow = [
  BoxShadow(color: Color(0x0F0D2337), blurRadius: 4, offset: Offset(0, 2)),
  BoxShadow(
    color: Color(0x4D0D2337), blurRadius: 32, spreadRadius: -10,
    offset: Offset(0, 16)),
];

ThemeData buildMobileTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    secondary: AppColors.amber,
    surface: Colors.white,
    error: AppColors.red,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: AppColors.pageTop,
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
        foregroundColor: AppColors.navy,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFCBD3DE), width: 1.5),
        textStyle: AppText.button,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.navy,
        textStyle: AppText.button,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: AppText.body.copyWith(color: AppColors.inkMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.blue, width: 2)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navy,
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
