import 'package:flutter/material.dart';

/// BluShift brand design tokens.
///
/// Sourced from the BluShift document design system: dark navy + white with a
/// blue accent, restrained borders, low-radius corners, and a calm, editorial
/// feel. Status colours are used sparingly for schedule/health coding only.
abstract final class BluShift {
  // Brand — sourced from the BluShift Revenue Planner design system.
  static const navy = Color(0xFF0F1D2F); // sidebar / cover
  static const navyMid = Color(0xFF162337); // panel
  static const navySurface = Color(0xFF1E2D42); // raised dark surface
  static const blue = Color(0xFF4A7CC9); // primary accent
  static const blueDark = Color(0xFF3F6CB4); // accent hover
  static const blueLight = Color(0xFF6B9BE0);
  static const blueMuted = Color(0xFF8FAFD4); // labels on dark
  static const pale = Color(0xFFDCE6F2);
  static const lightBlue = Color(0xFFE7EEF9); // soft accent fill / track

  // Neutrals
  static const ink = Color(0xFF1A2744); // primary text
  static const heading = Color(0xFF1A2744); // headings
  static const body = Color(0xFF475569);
  static const muted = Color(0xFF94A3B8);
  static const faint = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
  static const borderSoft = Color(0xFFEEF2F7);
  static const surface = Color(0xFFFFFFFF);
  static const canvas = Color(0xFFF3F6FB); // page wash
  static const wash = Color(0xFFF4F7FB); // soft row / panel fill

  // Status (schedule / health coding only)
  static const green = Color(0xFF16A34A);
  static const amber = Color(0xFFD97706);
  static const purple = Color(0xFF7C3AED);
  static const red = Color(0xFFDC2626);

  // Status soft backgrounds
  static const greenBg = Color(0xFFE8F6EE);
  static const amberBg = Color(0xFFFDF3E4);
  static const purpleBg = Color(0xFFEFE7FB);
  static const redBg = Color(0xFFFDECEC);
  static const blueBg = lightBlue;

  // Subtle card drop shadow (reference uses 0 1px 2px rgba(15,29,47,0.04)).
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x140F1D2F), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const fontFamily = 'Inter';
  static const monoFamily = 'JetBrains Mono';
  static const fontFallback = <String>['Roboto', 'Arial'];

  /// Small uppercase section/eyebrow label used across screens.
  static const TextStyle sectionLabel = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: muted,
  );

  /// Monospace style for data values (dates, hours, IDs, percentages).
  static const TextStyle mono = TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: <String>['monospace'],
    fontWeight: FontWeight.w600,
    color: navy,
  );
}

abstract final class AppTheme {
  static ThemeData light() {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: BluShift.blue,
          brightness: Brightness.light,
        ).copyWith(
          primary: BluShift.blue,
          onPrimary: Colors.white,
          secondary: BluShift.navy,
          onSecondary: Colors.white,
          surface: BluShift.surface,
          onSurface: BluShift.ink,
          outlineVariant: BluShift.border,
          surfaceTint: Colors.transparent,
        );

    TextStyle t(
      double size,
      FontWeight weight, {
      Color color = BluShift.ink,
      double? spacing,
      double? height,
    }) => TextStyle(
      fontFamily: BluShift.fontFamily,
      fontFamilyFallback: BluShift.fontFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: height,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: BluShift.canvas,
      fontFamily: BluShift.fontFamily,
      fontFamilyFallback: BluShift.fontFallback,
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(
        displaySmall: t(
          30,
          FontWeight.w800,
          color: BluShift.heading,
          spacing: -0.6,
          height: 1.1,
        ),
        headlineMedium: t(
          25,
          FontWeight.w800,
          color: BluShift.heading,
          spacing: -0.4,
        ),
        headlineSmall: t(20, FontWeight.w700, color: BluShift.heading),
        titleLarge: t(20, FontWeight.w700, color: BluShift.heading),
        titleMedium: t(15.5, FontWeight.w600, color: BluShift.ink),
        titleSmall: t(13, FontWeight.w600, color: BluShift.ink),
        bodyLarge: t(15, FontWeight.w400, color: BluShift.ink, height: 1.45),
        bodyMedium: t(14, FontWeight.w400, color: BluShift.body, height: 1.45),
        bodySmall: t(12.5, FontWeight.w400, color: BluShift.muted),
        labelLarge: t(14, FontWeight.w600),
        labelSmall: t(11, FontWeight.w700, color: BluShift.muted, spacing: 1.1),
      ),
      cardTheme: CardThemeData(
        color: BluShift.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x140F1D2F),
        elevation: 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: BluShift.borderSoft),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: BluShift.border,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: BluShift.body),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: BluShift.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: BluShift.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: BluShift.blue, width: 1.5),
        ),
        labelStyle: const TextStyle(color: BluShift.muted),
        floatingLabelStyle: const TextStyle(color: BluShift.blue),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: BluShift.blue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: BluShift.blue.withValues(alpha: 0.35),
          textStyle: const TextStyle(
            fontFamily: BluShift.fontFamily,
            fontFamilyFallback: BluShift.fontFallback,
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BluShift.navy,
          side: const BorderSide(color: BluShift.border),
          textStyle: const TextStyle(
            fontFamily: BluShift.fontFamily,
            fontFamilyFallback: BluShift.fontFallback,
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: BluShift.blueDark,
          textStyle: const TextStyle(
            fontFamily: BluShift.fontFamily,
            fontFamilyFallback: BluShift.fontFallback,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? BluShift.lightBlue
                : Colors.white,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? BluShift.navy
                : BluShift.muted,
          ),
          textStyle: WidgetStatePropertyAll(
            t(13.5, FontWeight.w600),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: BluShift.border),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: BluShift.wash,
        selectedColor: BluShift.lightBlue,
        side: const BorderSide(color: BluShift.border),
        labelStyle: t(12.5, FontWeight.w600, color: BluShift.body),
        secondaryLabelStyle: t(12.5, FontWeight.w600, color: BluShift.navy),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        titleTextStyle: t(19, FontWeight.w700, color: BluShift.heading),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: BluShift.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: BluShift.navy,
        contentTextStyle: const TextStyle(
          fontFamily: BluShift.fontFamily,
          fontFamilyFallback: BluShift.fontFallback,
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
