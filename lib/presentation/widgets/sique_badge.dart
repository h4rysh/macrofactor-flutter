import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';

/// Matte Obsidian pill badge with subtle tinted surface and hairline border.
class SiqueBadge extends StatelessWidget {
  const SiqueBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.textColor,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.xlBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor ?? color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor ?? color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
