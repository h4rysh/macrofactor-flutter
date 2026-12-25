import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Animated icon morph with spring scale-pop, subtle rotation, and crossfade.
///
/// Honors [MediaQuery.disableAnimationsOf] by swapping immediately.
class SiqueMorphIcon extends StatelessWidget {
  const SiqueMorphIcon({
    super.key,
    required this.icon,
    this.size = 20,
    this.color,
    this.duration = AppMotion.fast,
    this.rotationTurns = -0.08,
  });

  final IconData icon;
  final double size;
  final Color? color;
  final Duration duration;
  final double rotationTurns;

  @override
  Widget build(BuildContext context) {
    final child = Icon(
      icon,
      key: ValueKey(icon),
      size: size,
      color: color,
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.expressiveOvershoot,
      switchOutCurve: AppMotion.easeOut,
      transitionBuilder: (child, animation) {
        final turns = Tween<double>(
          begin: rotationTurns,
          end: 0.0,
        ).animate(animation);
        final scale = Tween<double>(
          begin: 0.78,
          end: 1.0,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: RotationTransition(
            turns: turns,
            child: ScaleTransition(
              scale: scale,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}
