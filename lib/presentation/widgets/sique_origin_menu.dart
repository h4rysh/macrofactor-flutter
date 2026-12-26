import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// An item descriptor for [showSiqueOriginMenu] and [SiqueOriginMenuButton].
@immutable
class SiqueOriginMenuItem<T> {
  const SiqueOriginMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
    this.isDestructive = false,
    this.isSelected = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final bool isDestructive;
  final bool isSelected;
}

/// Shows a crisp Matte Obsidian menu anchored directly to the triggering widget's
/// [RenderBox] bounds, animating scale (`0.94 -> 1.0`) + fade from the exact
/// trigger corner over `170ms` ([AppMotion.stitchEaseOut]).
Future<T?> showSiqueOriginMenu<T>({
  required BuildContext context,
  required List<SiqueOriginMenuItem<T>> items,
  GlobalKey? anchorKey,
  RenderBox? anchorBox,
  double minWidth = 192.0,
}) async {
  if (items.isEmpty) return null;

  final resolvedBox =
      anchorBox ??
      (anchorKey?.currentContext?.findRenderObject() as RenderBox?) ??
      (context.findRenderObject() as RenderBox?);
  final screenSize = MediaQuery.sizeOf(context);
  final safePadding = MediaQuery.paddingOf(context);
  final disableAnimations = MediaQuery.disableAnimationsOf(context);

  final anchorRect = resolvedBox != null && resolvedBox.hasSize
      ? (resolvedBox.localToGlobal(Offset.zero) & resolvedBox.size)
      : Rect.fromCenter(
          center: Offset(screenSize.width / 2, screenSize.height / 2),
          width: 48,
          height: 48,
        );

  final estimatedMenuHeight = (items.length * 48.0 + 12.0).clamp(60.0, 360.0);
  final spaceBelow =
      screenSize.height - safePadding.bottom - anchorRect.bottom - 8.0;
  final openUpward =
      spaceBelow < estimatedMenuHeight &&
      (anchorRect.top - safePadding.top) > spaceBelow;
  final alignRight = anchorRect.center.dx > screenSize.width / 2;

  final originAlignment = Alignment(
    alignRight ? 1.0 : -1.0,
    openUpward ? 1.0 : -1.0,
  );

  const edgeMargin = 12.0;
  final effectiveMaxWidth = math
      .max(0.0, screenSize.width - edgeMargin * 2)
      .clamp(0.0, 300.0);
  final effectiveMinWidth = math.min(minWidth, effectiveMaxWidth);
  final maxHorizontalOffset = math.max(
    edgeMargin,
    screenSize.width - effectiveMinWidth - edgeMargin,
  );

  double? left;
  double? right;
  if (alignRight) {
    right = (screenSize.width - anchorRect.right).clamp(
      edgeMargin,
      maxHorizontalOffset,
    );
  } else {
    left = anchorRect.left.clamp(edgeMargin, maxHorizontalOffset);
  }

  double? top;
  double? bottom;
  final availableHeight = openUpward
      ? math.max(0.0, anchorRect.top - safePadding.top - edgeMargin)
      : math.max(0.0, spaceBelow);
  if (openUpward) {
    final maxBottom = math.max(
      safePadding.bottom + edgeMargin,
      screenSize.height - 64.0,
    );
    bottom = (screenSize.height - anchorRect.top + 6.0).clamp(
      safePadding.bottom + edgeMargin,
      maxBottom,
    );
  } else {
    final maxTop = math.max(
      safePadding.top + edgeMargin,
      screenSize.height - 64.0,
    );
    top = (anchorRect.bottom + 6.0).clamp(safePadding.top + edgeMargin, maxTop);
  }
  final maxHeight = math
      .min(420.0, math.max(120.0, availableHeight))
      .toDouble();

  AppHaptics.selectionClick();

  final sc = context.sc;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss menu',
    barrierColor: Colors.transparent,
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 170),
    pageBuilder: (dialogContext, _, __) {
      return Stack(
        children: [
          Positioned(
            left: left,
            right: right,
            top: top,
            bottom: bottom,
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: effectiveMinWidth,
                  maxWidth: effectiveMaxWidth,
                  maxHeight: maxHeight,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.cardBorder, width: 1.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                      BoxShadow(
                        color: sc.cardShadow,
                        blurRadius: 24,
                        spreadRadius: -2,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: AppRadii.mdBorderRadius,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final item in items)
                            _OriginMenuRow<T>(
                              item: item,
                              onTap: () {
                                AppHaptics.selectionClick();
                                Navigator.of(dialogContext).pop(item.value);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      if (disableAnimations) return child;
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final t = animation.status == AnimationStatus.reverse
              ? Curves.easeIn.transform(animation.value)
              : AppMotion.stitchEaseOut.transform(animation.value);
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.scale(
              alignment: originAlignment,
              scale: 0.94 + (0.06 * t),
              child: child,
            ),
          );
        },
      );
    },
  );
}

class _OriginMenuRow<T> extends StatelessWidget {
  const _OriginMenuRow({required this.item, required this.onTap});

  final SiqueOriginMenuItem<T> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final textColor = item.isDestructive ? sc.errorText : sc.textPrimary;
    final iconColor =
        item.iconColor ??
        (item.isDestructive ? sc.errorText : sc.textSecondary);

    return Semantics(
      button: true,
      selected: item.isSelected,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor: sc.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.icon != null) ...[
                  Icon(item.icon, size: 20, color: iconColor),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: item.isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
                if (item.isSelected) ...[
                  const SizedBox(width: 10),
                  Icon(Icons.check_rounded, size: 18, color: sc.accent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable trigger button that opens an origin-aware menu via
/// [showSiqueOriginMenu].
class SiqueOriginMenuButton<T> extends StatefulWidget {
  const SiqueOriginMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.icon,
    this.child,
    this.tooltip,
    this.minWidth = 192.0,
  }) : assert(icon != null || child != null, 'Provide either icon or child');

  final List<SiqueOriginMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final Widget? icon;
  final Widget? child;
  final String? tooltip;
  final double minWidth;

  @override
  State<SiqueOriginMenuButton<T>> createState() =>
      _SiqueOriginMenuButtonState<T>();
}

class _SiqueOriginMenuButtonState<T> extends State<SiqueOriginMenuButton<T>> {
  final GlobalKey _anchorKey = GlobalKey();

  Future<void> _openMenu() async {
    final result = await showSiqueOriginMenu<T>(
      context: context,
      items: widget.items,
      anchorKey: _anchorKey,
      minWidth: widget.minWidth,
    );
    if (result != null && mounted) {
      widget.onSelected(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.icon != null) {
      return IconButton(
        key: _anchorKey,
        tooltip: widget.tooltip,
        onPressed: _openMenu,
        icon: widget.icon!,
      );
    }

    final trigger = InkWell(
      key: _anchorKey,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      onTap: _openMenu,
      child: widget.child!,
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: trigger);
    }
    return trigger;
  }
}
