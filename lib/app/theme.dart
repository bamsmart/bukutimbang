import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Design system tokens matching `docs/desain/README.md` (v2) with offline
/// bundled `Geist` typography, tabular numerals, and lightweight brand-tinted
/// elevation adapted from `jaga_komplek`.
class AppTheme {
  AppTheme._();

  static const String fontFamily = 'Geist';
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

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

  // ── Brand-tinted Shadows (avoid muddy grey elevation) ───────────────────
  static const List<BoxShadow> cardShadows = [
    BoxShadow(
      color: Color(0x0A0C1F17),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
    BoxShadow(
      color: Color(0x1407472F),
      blurRadius: 20,
      spreadRadius: -10,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> heroShadows = [
    BoxShadow(
      color: Color(0x2407472F),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 12),
    ),
  ];

  // ── Typography ──────────────────────────────────────────────────────────
  static const TextStyle weightNumberStyle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 72,
    fontWeight: FontWeight.w800,
    height: 1.05,
    letterSpacing: -1.2,
    color: textColor,
    fontFeatures: tabularFigures,
  );

  static const TextStyle questionTitleStyle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 29,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.4,
    color: textColor,
    fontFeatures: tabularFigures,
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

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(buttonRadius),
      borderSide: const BorderSide(color: borderColor, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: onPrimaryColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: onPrimaryColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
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
            fontFamily: fontFamily,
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
          side: const BorderSide(color: primaryColor, width: 1.5),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: const BorderSide(color: errorColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: const BorderSide(color: errorColor, width: 2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textColor,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: onPrimaryColor,
          fontFeatures: tabularFigures,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primaryColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      textTheme: const TextTheme(
        headlineMedium: questionTitleStyle,
        titleLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: textColor,
          fontFeatures: tabularFigures,
        ),
        titleMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textColor,
          fontFeatures: tabularFigures,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          color: textColor,
          fontFeatures: tabularFigures,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          color: secondaryTextColor,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}
