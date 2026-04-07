import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// idonce Style Guide — bold headlines, minimal decoration, generous spacing.
/// Display: Space Grotesk 700 (uppercase, tight tracking)
/// Body: Inter 400/500 (clean, readable)
class AppTheme {
  // Brand colors — intentionally few
  static const primary = Color(0xFF7c3aed);
  static const primaryLight = Color(0xFFede9fe);
  static const primaryMuted = Color(0xFFc4b5fd);
  static const accent = Color(0xFF22c55e);
  static const accentLight = Color(0xFFdcfce7);

  // Warm neutrals (Stone palette)
  static const _bg = Color(0xFFfafaf9);
  static const _surface = Colors.white;
  static const _border = Color(0xFFe7e5e4);
  static const _muted = Color(0xFFa8a29e);
  static const _text = Color(0xFF0a0a0a);
  static const _subtleBg = Color(0xFFf5f5f4);

  // Typography
  static final _bodyFont = GoogleFonts.inter().fontFamily;
  static final _displayFont = GoogleFonts.spaceGrotesk().fontFamily;

  // Radii — pill for buttons, subtle for cards
  static final _radiusPill = BorderRadius.circular(50);
  static final _radiusCard = BorderRadius.circular(16);
  static final _radiusSm = BorderRadius.circular(10);

  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: _bodyFont,
    brightness: Brightness.light,
    colorScheme: ColorScheme.light(
      primary: primary,
      onPrimary: Colors.white,
      secondary: const Color(0xFF9461fb),
      surface: _bg,
      onSurface: _text,
      surfaceContainerHighest: _subtleBg,
      outline: _muted,
      error: const Color(0xFFef4444),
    ),
    scaffoldBackgroundColor: _bg,

    // AppBar — clean, no decoration
    appBarTheme: AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: _bg,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: _displayFont,
        color: _text,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
    ),

    // Cards — minimal, thin border only
    cardTheme: CardThemeData(
      elevation: 0,
      color: _surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: _radiusCard,
        side: const BorderSide(color: _border, width: 1),
      ),
    ),

    dividerTheme: const DividerThemeData(color: _border, thickness: 1),

    // Buttons — pill shape, black primary
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        backgroundColor: _text,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: _radiusPill),
        textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: _bodyFont),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        shape: RoundedRectangleBorder(borderRadius: _radiusPill),
        side: const BorderSide(color: _border, width: 1.5),
        foregroundColor: _text,
        textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, fontFamily: _bodyFont),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _muted,
        textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, fontFamily: _bodyFont),
      ),
    ),

    // Chips — pill, subtle
    chipTheme: ChipThemeData(
      backgroundColor: _subtleBg,
      side: const BorderSide(color: _border),
      shape: RoundedRectangleBorder(borderRadius: _radiusPill),
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _muted),
      padding: const EdgeInsets.symmetric(horizontal: 6),
    ),

    // SnackBar
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: _text,
      shape: RoundedRectangleBorder(borderRadius: _radiusSm),
    ),

    // Bottom Navigation — clean, no indicator background
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: _surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
        fontSize: 11, fontFamily: _bodyFont,
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
        color: states.contains(WidgetState.selected) ? _text : _muted,
      )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
        size: 22,
        color: states.contains(WidgetState.selected) ? _text : _muted,
      )),
    ),

    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4)),

    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: _radiusSm, borderSide: const BorderSide(color: _border)),
      enabledBorder: OutlineInputBorder(borderRadius: _radiusSm, borderSide: const BorderSide(color: _border)),
      focusedBorder: OutlineInputBorder(borderRadius: _radiusSm, borderSide: const BorderSide(color: primary)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: _surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),

    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: _radiusCard),
      surfaceTintColor: Colors.transparent,
    ),

    // Text — display uses Space Grotesk via manual override in widgets
    textTheme: TextTheme(
      // Headlines — will be overridden with Space Grotesk in display contexts
      headlineSmall: TextStyle(fontFamily: _displayFont, fontWeight: FontWeight.w700, fontSize: 24, letterSpacing: -1, color: _text),
      titleLarge: TextStyle(fontFamily: _displayFont, fontWeight: FontWeight.w700, fontSize: 20, letterSpacing: -0.5, color: _text),
      titleMedium: TextStyle(fontFamily: _displayFont, fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.3, color: _text),
      titleSmall: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _text),
      bodyLarge: const TextStyle(fontSize: 15, color: _text),
      bodyMedium: const TextStyle(fontSize: 14, color: _text),
      bodySmall: const TextStyle(fontSize: 13, color: _muted),
      labelSmall: const TextStyle(fontSize: 11, letterSpacing: 0, color: _muted),
    ),
  );

  static final dark = light.copyWith(brightness: Brightness.dark);
}
