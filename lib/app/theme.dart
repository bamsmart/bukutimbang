import 'package:flutter/material.dart';

/// Design system tokens matching `docs/desain/README.md` (v2).
class AppTheme {
  AppTheme._();

  // ── Colors (`docs/desain/README.md`) ────────────────────────────────────
  static const Color backgroundColor = Color(0xFFF1F5F2);
  static const Color surfaceColor = Color(0xFFFFFFFF);
  static const Color textColor = Color(0xFF0C1F17);
  static const Color secondaryTextColor = Color(0xFF52655B);
  static const Color borderColor = Color(0xFFE4EBE6);

  static const Color primaryColor = Color(0xFF0A6843);
  static const Color onPrimaryColor = Color(0xFFFFFFFF);
  static const Color darkGreenColor = Color(0xFF07472F);
  static const Color onDarkGreenMutedColor = Color(0xFFA9CDBB);
  static const Color lightGreenSurfaceColor = Color(0xFFE2F3E9);
  static const Color highlightAccentColor = Color(0xFFC8F169);

  static const Color warningBackgroundColor = Color(0xFFFFF3D6);
  static const Color warningTextColor = Color(0xFF7A4B00);
  static const Color errorBackgroundColor = Color(0xFFFDECEA);
  static const Color errorColor = Color(0xFFB42318);
  static const Color onErrorColor = Color(0xFFFFFFFF);

  // ── Spacing, Radii, and Touch Targets ───────────────────────────────────
  static const double screenPadding = 16.0;
  static const double cardGap = 10.0;
  static const double cardRadius = 20.0;
  static const double numberCardRadius = 24.0;
  static const double buttonRadius = 16.0;
  static const double primaryButtonMinHeight = 58.0;
  static const double secondaryButtonMinHeight = 48.0;

  // ── Typography ──────────────────────────────────────────────────────────
  static const TextStyle weightNumberStyle = TextStyle(
    fontSize: 72,
    fontWeight: FontWeight.w800,
    height: 1.05,
    color: textColor,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle questionTitleStyle = TextStyle(
    fontSize: 29,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: textColor,
  );

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: primaryColor,
      onPrimary: onPrimaryColor,
      secondary: darkGreenColor,
      onSecondary: onPrimaryColor,
      surface: surfaceColor,
      onSurface: textColor,
      onSurfaceVariant: secondaryTextColor,
      outline: borderColor,
      error: errorColor,
      onError: onErrorColor,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: onPrimaryColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: colorScheme.outline, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, primaryButtonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, secondaryButtonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: colorScheme.primary, width: 1.5),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: questionTitleStyle,
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: textColor,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          color: secondaryTextColor,
        ),
      ),
    );
  }
}
