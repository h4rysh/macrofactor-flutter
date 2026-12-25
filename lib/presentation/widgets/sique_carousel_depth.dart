import 'package:flutter/material.dart';

/// Adds subtle scroll-linked scale (`0.96 -> 1.0`) and opacity (`0.82 -> 1.0`)
/// depth to [PageView] children during step transitions.
///
/// Respects [MediaQuery.disableAnimationsOf(context)] by returning [child]
/// directly with zero transforms.
class SiqueCarouselPageItem extends StatelessWidget {
  const SiqueCarouselPageItem({
    super.key,
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: controller,
        child: child,
        builder: (context, child) {
          final double page =
              controller.hasClients && controller.position.hasContentDimensions
                  ? (controller.page ?? controller.initialPage.toDouble())
                  : controller.initialPage.toDouble();
          final dist = (page - index).abs().clamp(0.0, 1.0);
          final scale = 1.0 - (0.04 * dist);
          final opacity = 1.0 - (0.18 * dist);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
