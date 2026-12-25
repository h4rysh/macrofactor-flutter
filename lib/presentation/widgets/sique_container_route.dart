import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';

/// Origin-anchored shared-element-style container morph route.
///
/// Expands from [sourceRect] with [sourceBorderRadius] and [sourceColor] into
/// the full destination screen wrapped in [SiqueSheetDepthHost]. Falls back
/// cleanly to a crisp horizontal slide + fade when [sourceRect] is unavailable
/// or degenerate, and collapses transitions when
/// [MediaQuery.disableAnimationsOf] is true.
class SiqueContainerRoute<T> extends PageRouteBuilder<T> {
  SiqueContainerRoute({
    required WidgetBuilder builder,
    this.sourceRect,
    this.sourceBorderRadius = const BorderRadius.all(Radius.circular(16)),
    this.sourceColor,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (context, _, __) =>
              SiqueSheetDepthHost(child: builder(context)),
          transitionsBuilder: (context, animation, _, child) =>
              _buildContainerTransition(
            context: context,
            animation: animation,
            child: child,
            sourceRect: sourceRect,
            sourceBorderRadius: sourceBorderRadius,
            sourceColor: sourceColor,
          ),
        );

  final Rect? sourceRect;
  final BorderRadius sourceBorderRadius;
  final Color? sourceColor;

  /// Captures the global bounding [Rect] of [context]'s [RenderBox], or returns
  /// `null` if unmounted, unsized, empty, or containing non-finite coordinates.
  static Rect? rectOf(BuildContext context) {
    if (!context.mounted) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      return null;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (!rect.isFinite) return null;
    return rect;
  }

  static Widget _buildContainerTransition({
    required BuildContext context,
    required Animation<double> animation,
    required Widget child,
    required Rect? sourceRect,
    required BorderRadius sourceBorderRadius,
    required Color? sourceColor,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    if (sourceRect == null || sourceRect.isEmpty || !sourceRect.isFinite) {
      return _buildFallbackSlide(animation, child);
    }

    final maxRadius = sourceRect.shortestSide / 2.0;
    final clampedSourceRadius = _clampBorderRadius(
      sourceBorderRadius,
      maxRadius,
    );
    final fillColor = sourceColor ?? context.sc.cardSurface;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final targetRect = Offset.zero & size;
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, inner) {
            final rawT = animation.value.clamp(0.0, 1.0);
            final curve = animation.status == AnimationStatus.reverse
                ? Curves.easeInOutCubic
                : AppMotion.stitchEaseOut;
            final t = curve.transform(rawT).clamp(0.0, 1.0);
            final currentRect = Rect.lerp(sourceRect, targetRect, t)!;
            final currentRadius =
                BorderRadius.lerp(clampedSourceRadius, BorderRadius.zero, t) ??
                    BorderRadius.zero;
            final childOpacity = (t / 0.5).clamp(0.0, 1.0);
            final scrimAlpha = 0.24 * t;

            return Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: scrimAlpha),
                  ),
                ),
                Positioned.fromRect(
                  rect: currentRect,
                  child: ClipRRect(
                    borderRadius: currentRadius,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: fillColor,
                        borderRadius: currentRadius,
                      ),
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: size.width,
                        maxWidth: size.width,
                        minHeight: size.height,
                        maxHeight: size.height,
                        child: Opacity(
                          opacity: childOpacity,
                          child: inner,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static BorderRadius _clampBorderRadius(
    BorderRadius radius,
    double maxRadius,
  ) {
    Radius clamp(Radius r) => Radius.elliptical(
          r.x.clamp(0.0, maxRadius),
          r.y.clamp(0.0, maxRadius),
        );
    return BorderRadius.only(
      topLeft: clamp(radius.topLeft),
      topRight: clamp(radius.topRight),
      bottomLeft: clamp(radius.bottomLeft),
      bottomRight: clamp(radius.bottomRight),
    );
  }

  static Widget _buildFallbackSlide(
    Animation<double> animation,
    Widget child,
  ) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, inner) {
        final rawT = animation.value.clamp(0.0, 1.0);
        final curve = animation.status == AnimationStatus.reverse
            ? Curves.easeInCubic
            : AppMotion.stitchEaseOut;
        final t = curve.transform(rawT).clamp(0.0, 1.0);
        final dx = (1.0 - t) * 16.0;
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(dx, 0), child: inner),
        );
      },
    );
  }
}
