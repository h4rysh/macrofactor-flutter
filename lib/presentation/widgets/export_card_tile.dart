import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Reusable card tile for data export and backup options.
class ExportCardTile extends StatelessWidget {
  final Key? actionKey;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String badgeText;
  final String primaryButtonLabel;
  final IconData primaryButtonIcon;
  final VoidCallback onPrimaryPressed;
  final String? secondaryButtonLabel;
  final IconData? secondaryButtonIcon;
  final VoidCallback? onSecondaryPressed;
  final Key? secondaryButtonKey;
  final bool isLoading;
  final bool isSecondaryLoading;
  final bool enabled;

  const ExportCardTile({
    super.key,
    this.actionKey,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.primaryButtonLabel,
    required this.primaryButtonIcon,
    required this.onPrimaryPressed,
    this.secondaryButtonLabel,
    this.secondaryButtonIcon,
    this.onSecondaryPressed,
    this.secondaryButtonKey,
    this.isLoading = false,
    this.isSecondaryLoading = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Container(
      key: actionKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                      ),
                    ),
                    Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (secondaryButtonLabel != null &&
                  onSecondaryPressed != null) ...[
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '$secondaryButtonLabel for $title',
                    child: OutlinedButton.icon(
                      key: secondaryButtonKey,
                      icon: isSecondaryLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              secondaryButtonIcon ?? Icons.preview_rounded,
                              size: 16,
                            ),
                      label: Text(secondaryButtonLabel!),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: sc.textPrimary,
                        side: BorderSide(color: sc.cardBorder),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadii.mdBorderRadius,
                        ),
                      ),
                      onPressed: (isLoading || isSecondaryLoading || !enabled)
                          ? null
                          : onSecondaryPressed,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Semantics(
                  button: true,
                  label: '$primaryButtonLabel for $title',
                  child: ElevatedButton.icon(
                    icon: isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(primaryButtonIcon, size: 16),
                    label: Text(primaryButtonLabel),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color.withAlpha(40),
                      foregroundColor: context.sc.textPrimary,
                      elevation: 0,
                      side: BorderSide(color: color.withAlpha(90)),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadii.mdBorderRadius,
                      ),
                    ),
                    onPressed: (isLoading || isSecondaryLoading || !enabled)
                        ? null
                        : onPrimaryPressed,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
