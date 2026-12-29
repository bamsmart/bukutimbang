import 'package:bukutimbang/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Lightweight surface card backed by a real [Material] widget (no
/// `AnimationController` overhead) so `ListTile`, `RadioListTile`,
/// `CheckboxListTile`, `SwitchListTile`, and `InkWell` ripples always render
/// cleanly and satisfy Flutter 3.50+ assertions.
class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.borderRadius,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final double? borderRadius;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius ?? AppTheme.cardRadius);
    final effectiveShadows = shadows ?? AppTheme.cardShadows;
    final side = BorderSide(
      color: borderColor ?? AppTheme.borderColor,
      width: borderWidth,
    );

    final material = Material(
      color: backgroundColor ?? AppTheme.surfaceColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: borderWidth > 0 ? side : BorderSide.none,
      ),
      child: Padding(padding: padding, child: child),
    );

    if (effectiveShadows.isEmpty) {
      return material;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: effectiveShadows,
      ),
      child: material,
    );
  }
}

/// Primary dark-green focal hero card (`#07472F`) with a subtle translucent
/// highlight orb in the top-right corner (`docs/desain/README.md` v2).
/// Use at most once per viewport.
class AppDarkHeroCard extends StatelessWidget {
  const AppDarkHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius =
        BorderRadius.circular(borderRadius ?? AppTheme.numberCardRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppTheme.heroShadows,
      ),
      child: Material(
        color: AppTheme.darkGreenColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: radius),
        child: Stack(
          children: [
            Positioned(
              top: -42,
              right: -36,
              child: IgnorePointer(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.highlightAccentColor.withValues(
                      alpha: 0.12,
                    ),
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Soft squircle icon plate (`#E2F3E9`) with brand green icon (`#0A6843`).
class AppTintedIcon extends StatelessWidget {
  const AppTintedIcon({
    super.key,
    required this.icon,
    this.backgroundColor,
    this.iconColor,
    this.size = 40,
    this.iconSize = 22,
    this.borderRadius = 12,
  });

  final IconData icon;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppTheme.lightGreenSurfaceColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        icon,
        color: iconColor ?? AppTheme.primaryColor,
        size: iconSize,
      ),
    );
  }
}

/// Edge-to-edge safe modal bottom sheet helper respecting system navigation
/// bars and soft keyboard insets (`viewInsetsOf`).
Future<T?> showAppModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: AppTheme.surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SingleChildScrollView(
            child: builder(sheetContext),
          ),
        ),
      );
    },
  );
}
