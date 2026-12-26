import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_sounds.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

enum SiqueButtonVariant { primary, secondary, destructive, ghost }

/// Parent-controlled async state for [SiqueButton] (stateless — no internal timers).
enum SiqueAsyncState { idle, loading, success, error }

/// Sovereign tactile button for the Sique Design System.
class SiqueButton extends StatelessWidget {
  const SiqueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = SiqueButtonVariant.primary,
    this.isLoading = false,
    this.asyncState,
    this.successLabel,
    this.haptic = SiqueHaptic.light,
    this.sound = SiqueSound.none,
    this.hapticOnPressDown = true,
    this.height = 52.0,
    this.width,
    this.borderRadius,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SiqueButtonVariant variant;
  final bool isLoading;
  final SiqueAsyncState? asyncState;
  final String? successLabel;
  final SiqueHaptic haptic;
  final SiqueSound sound;
  final bool hapticOnPressDown;
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveRadius = borderRadius ?? AppRadii.button;
    final effectiveState = asyncState ??
        (isLoading ? SiqueAsyncState.loading : SiqueAsyncState.idle);
    final isInteractive =
        onPressed != null && effectiveState != SiqueAsyncState.loading;

    Color bg;
    Color fg;
    Border? border;

    if (effectiveState == SiqueAsyncState.success) {
      bg = sc.success;
      fg = sc.buttonText;
    } else if (effectiveState == SiqueAsyncState.error) {
      bg = sc.errorText;
      fg = sc.buttonText;
    } else {
      switch (variant) {
        case SiqueButtonVariant.primary:
          bg = isInteractive ? sc.buttonBackground : sc.cardElevated;
          fg = isInteractive ? sc.buttonForeground : sc.textMuted;
          break;
        case SiqueButtonVariant.secondary:
          bg = sc.cardElevated;
          fg = isInteractive ? sc.textPrimary : sc.textMuted;
          border = Border.all(color: sc.cardBorder);
          break;
        case SiqueButtonVariant.destructive:
          bg = isInteractive ? sc.errorText : sc.cardElevated;
          fg = isInteractive ? sc.buttonText : sc.textMuted;
          break;
        case SiqueButtonVariant.ghost:
          bg = Colors.transparent;
          fg = isInteractive ? sc.textPrimary : sc.textMuted;
          break;
      }
    }

    final Widget innerContent;
    if (effectiveState == SiqueAsyncState.loading) {
      innerContent = SizedBox(
        key: const ValueKey('sique_btn_loading'),
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: fg,
        ),
      );
    } else if (effectiveState == SiqueAsyncState.success) {
      innerContent = Row(
        key: const ValueKey('sique_btn_success'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_rounded, size: 18, color: fg),
          const SizedBox(width: 8),
          Text(
            successLabel ?? label,
            style: AppTypography.labelLarge.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    } else {
      innerContent = Row(
        key: ValueKey('sique_btn_${effectiveState.name}_$label'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: AppTypography.labelLarge.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    final animDuration = disableAnimations ? Duration.zero : AppMotion.micro;

    final semanticText = effectiveState == SiqueAsyncState.loading
        ? '$label, loading'
        : effectiveState == SiqueAsyncState.success
            ? (successLabel ?? label)
            : label;

    return SiqueBouncy(
      enabled: isInteractive,
      scaleDown: 0.97,
      haptic: haptic,
      sound: sound,
      hapticOnPressDown: hapticOnPressDown,
      semanticLabel: semanticText,
      focusBorderRadius: effectiveRadius,
      focusBorderColor:
          variant == SiqueButtonVariant.primary ? sc.textPrimary : null,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: animDuration,
          curve: AppMotion.stitchEaseOut,
          height: height,
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: effectiveRadius,
            border: border,
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: animDuration,
            switchInCurve: AppMotion.stitchEaseOut,
            switchOutCurve: Curves.easeInCubic,
            child: innerContent,
          ),
        ),
      ),
    );
  }
}
