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
    this.scaleDown = 0.982,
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

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveBg =
        backgroundColor ?? (isElevated ? sc.cardElevated : sc.cardSurface);
    final effectiveBorder = border ??
        (borderColor != null
            ? Border.all(color: borderColor!, width: 1.0)
            : (isLight ? null : Border.all(color: sc.cardBorder, width: 0.6)));
    final effectiveRadius = borderRadius ?? BorderRadius.circular(22);

    final cardContent = AnimatedContainer(
      duration: disableAnimations ? Duration.zero : AppMotion.micro,
      curve: AppMotion.stitchEaseOut,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: effectiveRadius,
        border: effectiveBorder,
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color: sc.cardShadow,
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
              if (isLight)
                BoxShadow(
                  color: sc.cardShadow,
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
            ],
      ),
      child: child,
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
