import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

enum SiqueButtonVariant { primary, secondary, destructive, ghost }

/// Sovereign tactile button for the Sique Design System.
class SiqueButton extends StatelessWidget {
  const SiqueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = SiqueButtonVariant.primary,
    this.isLoading = false,
    this.height = 52.0,
    this.width,
    this.borderRadius,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SiqueButtonVariant variant;
  final bool isLoading;
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? AppRadii.button;
    final isEnabled = onPressed != null && !isLoading;

    Color bg;
    Color fg;
    Border? border;

    switch (variant) {
      case SiqueButtonVariant.primary:
        bg = isEnabled ? AppColors.calories : AppColors.calories.withAlpha(80);
        fg = AppColors.buttonForeground;
        break;
      case SiqueButtonVariant.secondary:
        bg = AppColors.cardElevated;
        fg = isEnabled ? AppColors.textPrimary : AppColors.textMuted;
        border = Border.all(color: AppColors.cardBorder);
        break;
      case SiqueButtonVariant.destructive:
        bg = isEnabled ? AppColors.protein : AppColors.protein.withAlpha(80);
        fg = AppColors.buttonForeground;
        break;
      case SiqueButtonVariant.ghost:
        bg = Colors.transparent;
        fg = isEnabled ? AppColors.textPrimary : AppColors.textMuted;
        break;
    }

    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: fg,
            ),
          )
        else ...[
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
      ],
    );

    return SiqueBouncy(
      enabled: isEnabled,
      onTap: () {
        AppHaptics.lightImpact();
        onPressed?.call();
      },
      child: Container(
        height: height,
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: effectiveRadius,
          border: border,
        ),
        alignment: Alignment.center,
        child: content,
      ),
    );
  }
}
