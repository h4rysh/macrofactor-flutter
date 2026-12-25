import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Bespoke pill chip replacing stock Material [ChoiceChip] on secondary screens.
class SiquePillChip extends StatelessWidget {
  const SiquePillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      enabled: true,
      label: label,
      onTap: () => onSelected(!selected),
      child: ExcludeSemantics(
        child: SiqueBouncy(
          scaleDown: 0.94,
          haptic: SiqueHaptic.selection,
          onTap: () => onSelected(!selected),
          child: AnimatedContainer(
            duration: disableAnimations ? Duration.zero : AppMotion.micro,
            curve: AppMotion.easeOut,
            constraints: const BoxConstraints(minHeight: 48),
            padding: padding,
            decoration: BoxDecoration(
              color: selected ? sc.buttonBackground : sc.cardElevated,
              borderRadius: AppRadii.xlBorderRadius,
              border: Border.all(
                color: selected ? sc.buttonBackground : sc.cardBorder,
                width: selected ? 1.2 : 0.8,
              ),
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? sc.buttonText : sc.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bespoke settings/list row replacing stock Material [ListTile] on secondary screens.
class SiqueSettingsRow extends StatelessWidget {
  const SiqueSettingsRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    subtitle!,
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );

    if (onTap == null) return content;
    return SiqueBouncy(
      scaleDown: 0.985,
      haptic: SiqueHaptic.light,
      onTap: onTap,
      child: content,
    );
  }
}

/// Bespoke toggle row replacing stock Material [SwitchListTile] on secondary screens.
class SiqueSwitchRow extends StatelessWidget {
  const SiqueSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
  });

  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        enabled: true,
        onTap: () => onChanged(!value),
        child: SiqueBouncy(
          scaleDown: 0.988,
          haptic: SiqueHaptic.selection,
          onTap: () => onChanged(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: padding,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          subtitle!,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExcludeSemantics(
                    child: IgnorePointer(
                      child: Switch(
                        value: value,
                        onChanged: onChanged,
                        activeThumbColor: sc.buttonText,
                        activeTrackColor: sc.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
