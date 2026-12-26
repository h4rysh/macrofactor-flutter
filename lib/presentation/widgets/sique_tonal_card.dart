import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Flagship Matte Obsidian tonal card component for the Sique Design System.
///
/// Features:
/// - Deep obsidian surface tones ([AppColors.cardSurface] / [AppColors.cardElevated]).
/// - Hairline border (1px solid [AppColors.cardBorder] or custom [borderColor]/[border]).
/// - Continuous curvature corner radius (default 22dp).
/// - Optional integrated tactile press bounce via [onTap] / [onLongPress].
class SiqueTonalCard extends StatelessWidget {
  const SiqueTonalCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.borderColor,
    this.border,
    this.borderRadius,
    this.padding = const EdgeInsets.all(24),
    this.margin,
    this.boxShadow,
    this.onTap,
    this.onLongPress,
    this.isElevated = false,
    this.enabled = true,
    this.enableHaptics = true,
    this.haptic,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.scaleDown = 0.972,
    this.animateChanges = false,
  });

  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;
  final BoxBorder? border;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final List<BoxShadow>? boxShadow;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isElevated;
  final bool enabled;
  final bool enableHaptics;
  final SiqueHaptic? haptic;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;
  final double scaleDown;
  final bool animateChanges;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveBg =
        backgroundColor ?? (isElevated ? sc.cardElevated : sc.cardSurface);
    final effectiveBorder =
        border ??
        (borderColor != null
            ? Border.all(color: borderColor!, width: 1.0)
            : (isLight
                  ? Border.all(color: sc.cardBorder, width: 1.0)
                  : Border.all(color: sc.cardBorder, width: 0.9)));
    final effectiveRadius = borderRadius ?? BorderRadius.circular(22);

    // Subtle top-lit dimensional gradient so cards carry tactile 3D weight
    final surfaceGradient = isLight
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.45, 1.0],
            colors: [
              effectiveBg,
              Color.lerp(effectiveBg, sc.cardElevated, 0.45) ?? effectiveBg,
              sc.cardElevated,
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.35, 1.0],
            colors: [
              Color.lerp(
                    effectiveBg,
                    Colors.white,
                    isElevated ? 0.075 : 0.055,
                  ) ??
                  effectiveBg,
              effectiveBg,
              Color.lerp(effectiveBg, Colors.black, 0.14) ?? effectiveBg,
            ],
          );

    final effectiveShadows =
        boxShadow ??
        (isLight
            ? [
                // Crisp tight porcelain contact shadow
                const BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 3,
                  offset: Offset(0, 1.5),
                ),
                // Whisper-tight lift without muddy gray halo
                const BoxShadow(
                  color: Color(0x0C000000),
                  blurRadius: 8,
                  spreadRadius: -2,
                  offset: Offset(0, 4),
                ),
              ]
            : [
                // Tight contact shadow directly beneath the card edge
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.65),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
                // Deeper ambient elevation shadow for 3D lift
                BoxShadow(
                  color: sc.cardShadow,
                  blurRadius: 22,
                  spreadRadius: -2,
                  offset: const Offset(0, 10),
                ),
              ]);

    final cardDecoration = BoxDecoration(
      gradient: surfaceGradient,
      borderRadius: effectiveRadius,
      border: effectiveBorder,
      boxShadow: effectiveShadows,
    );
    final cardInner = CustomPaint(
      foregroundPainter: _TopSpecularRimPainter(
        borderRadius: effectiveRadius,
        topColor: isLight
            ? Colors.white.withValues(alpha: 0.92)
            : sc.specularHighlightTop,
        bottomColor: sc.specularHighlightBottom,
      ),
      child: Padding(padding: padding, child: child),
    );
    final cardContent = animateChanges && !disableAnimations
        ? AnimatedContainer(
            duration: AppMotion.micro,
            curve: AppMotion.easeOut,
            margin: margin,
            decoration: cardDecoration,
            child: cardInner,
          )
        : Container(
            margin: margin,
            decoration: cardDecoration,
            child: cardInner,
          );

    if (onTap != null || onLongPress != null) {
      return SiqueBouncy(
        onTap: onTap,
        onLongPress: onLongPress,
        enabled: enabled,
        enableHaptics: enableHaptics,
        haptic: haptic,
        scaleDown: scaleDown,
        semanticLabel: semanticLabel,
        focusNode: focusNode,
        autofocus: autofocus,
        focusBorderRadius: effectiveRadius,
        child: cardContent,
      );
    }

    return cardContent;
  }
}

/// Paints a crisp 1px top-lit specular rim around the card border so dark and
/// light surfaces read with subtle hardware-like 3D beveling.
class _TopSpecularRimPainter extends CustomPainter {
  const _TopSpecularRimPainter({
    required this.borderRadius,
    required this.topColor,
    required this.bottomColor,
  });

  final BorderRadius borderRadius;
  final Color topColor;
  final Color bottomColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(0.75);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.28, 1.0],
        colors: [
          topColor,
          topColor.withValues(alpha: topColor.a * 0.18),
          bottomColor,
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_TopSpecularRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.topColor != topColor ||
      oldDelegate.bottomColor != bottomColor;
}
