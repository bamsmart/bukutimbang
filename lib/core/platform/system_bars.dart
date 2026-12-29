import 'package:bukutimbang/app/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Edge-to-edge system bar configuration for Android (API 24–36+) and tests.
///
/// Draws behind transparent status and navigation bars while matching icon
/// brightness to the surface behind each bar so buttons stay legible under
/// bright outdoor sunlight.
abstract final class AppSystemBars {
  /// Enables edge-to-edge mode once at app startup on Android devices.
  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(overlayStyle());
  }

  /// Overlay style for screens with a light canvas background.
  ///
  /// Pass [bottom] to match a colored bottom bar so navigation bar icons
  /// automatically switch between light and dark contrast.
  static SystemUiOverlayStyle overlayStyle({
    Color? bottom,
    Brightness topIcons = Brightness.dark,
  }) {
    final navBg = bottom ?? AppTheme.backgroundColor;
    final navIsDark = navBg.computeLuminance() < 0.4;
    final navIcons = navIsDark ? Brightness.light : Brightness.dark;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: topIcons,
      statusBarBrightness:
          topIcons == Brightness.light ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: navIcons,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// Overlay style for pages whose top edge is a dark green header or AppBar.
  static SystemUiOverlayStyle onDarkHeader({Color? bottom}) => overlayStyle(
        bottom: bottom,
        topIcons: Brightness.light,
      );
}
