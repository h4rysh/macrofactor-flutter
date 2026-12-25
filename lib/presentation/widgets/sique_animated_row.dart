import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Smoothly expands/collapses and fades dynamic timeline/list rows.
///
/// Uses [AnimatedSize] + [AnimatedOpacity] with critically-damped easing and
/// skips motion entirely when [MediaQuery.disableAnimationsOf] is true.
class SiqueAnimatedRow extends StatelessWidget {
  const SiqueAnimatedRow({
    super.key,
    required this.visible,
    required this.child,
    this.duration = AppMotion.inlineSize,
    this.alignment = Alignment.topCenter,
  });

  final bool visible;
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveDuration = disableAnimations ? Duration.zero : duration;

    return AnimatedSize(
      duration: effectiveDuration,
      curve: AppMotion.easeOut,
      alignment: alignment,
      clipBehavior: Clip.hardEdge,
      child: AnimatedOpacity(
        duration: effectiveDuration,
        curve: AppMotion.easeOut,
        opacity: visible ? 1.0 : 0.0,
        child: visible ? child : const SizedBox.shrink(),
      ),
    );
  }
}
