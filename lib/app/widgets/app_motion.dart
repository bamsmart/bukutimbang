import 'package:bukutimbang/app/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Snappy, lightweight motion tokens adapted from `jaga_komplek` so
/// interactions feel responsive even on low-RAM Android phones.
final class AppMotion {
  const AppMotion._();

  static const Duration press = Duration(milliseconds: 110);
  static const Duration release = Duration(milliseconds: 200);

  /// True when the OS requests reduced animations.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Tactile tap wrapper that slightly scales down and applies a subtle press
/// overlay, respecting reduced-motion accessibility settings and completing
/// finitely so `pumpAndSettle` in widget tests never hangs.
class AppPressable extends StatefulWidget {
  const AppPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius,
    this.pressedScale = 0.98,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final double pressedScale;
  final bool haptic;
  final String? semanticLabel;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduced = AppMotion.reduced(context);
    final pressed = _pressed && enabled;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _setPressed(true) : null,
          onTapUp: enabled ? (_) => _setPressed(false) : null,
          onTapCancel: enabled ? () => _setPressed(false) : null,
          onTap: enabled
              ? () {
                  if (widget.haptic) HapticFeedback.selectionClick();
                  widget.onTap!();
                }
              : null,
          child: AnimatedScale(
            scale: pressed && !reduced ? widget.pressedScale : 1,
            duration: pressed ? AppMotion.press : AppMotion.release,
            curve: pressed ? Curves.easeOut : Curves.easeOutCubic,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                widget.child,
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: pressed ? 1 : 0,
                      duration: pressed ? AppMotion.press : AppMotion.release,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0x0F0C1F17),
                          borderRadius: widget.borderRadius ??
                              BorderRadius.circular(AppTheme.cardRadius),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
