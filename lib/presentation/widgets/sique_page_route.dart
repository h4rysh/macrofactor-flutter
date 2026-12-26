import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';

/// Unified Sique route transition grammar replacing stock iOS Cupertino pushes.
///
/// - [SiquePageRoute.push]: crisp `16px` horizontal slide + fade (`240ms`, `easeOut`).
/// - [SiquePageRoute.modal]: gentle `24px` vertical rise + fade (`240ms`, `easeOut`).
/// - [SiquePageRoute.spatialRise]: fluid ~8% vertical glide + `0.975 -> 1.0` scale +
///   `28px -> 0px` top corner morph over a receding background screen driven by
///   [SiqueSheetDepthScope] (`320ms` forward, `240ms` reverse).
/// - Respects [MediaQuery.disableAnimationsOf] by collapsing transitions to `Duration.zero`.
class SiquePageRoute<T> extends PageRouteBuilder<T> {
  SiquePageRoute.push({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog = false,
  }) : super(
          transitionDuration: AppMotion.normal,
          reverseTransitionDuration: AppMotion.fast,
          pageBuilder: (context, _, __) =>
              SiqueSheetDepthHost(child: builder(context)),
          transitionsBuilder: (context, animation, _, child) =>
              _buildHorizontalSlide(context, animation, child),
        );

  SiquePageRoute.modal({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          fullscreenDialog: true,
          transitionDuration: AppMotion.normal,
          reverseTransitionDuration: AppMotion.fast,
          pageBuilder: (context, _, __) =>
              SiqueSheetDepthHost(child: builder(context)),
          transitionsBuilder: (context, animation, _, child) =>
              _buildVerticalRise(context, animation, child),
        );

  /// Creates a fluid spatial layer rise route that smoothly glides up over a
  /// softly receding background screen via [SiqueSheetDepthScope].
  static PageRoute<T> spatialRise<T>({
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    return _SiqueSpatialRiseRoute<T>(
      builder: builder,
      settings: settings,
    );
  }

  static Widget _buildHorizontalSlide(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = animation.drive(
      CurveTween(curve: AppMotion.easeOut),
    );
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        child: child,
        builder: (context, inner) {
          final dx = (1.0 - curved.value) * 16.0;
          return Transform.translate(offset: Offset(dx, 0), child: inner);
        },
      ),
    );
  }

  static Widget _buildVerticalRise(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = animation.drive(
      CurveTween(curve: AppMotion.easeOut),
    );
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        child: child,
        builder: (context, inner) {
          final dy = (1.0 - curved.value) * 24.0;
          return Transform.translate(offset: Offset(0, dy), child: inner);
        },
      ),
    );
  }
}

class _SiqueSpatialRiseRoute<T> extends PageRoute<T> {
  _SiqueSpatialRiseRoute({
    required this.builder,
    super.settings,
  });

  final WidgetBuilder builder;
  static const Curve _forwardCurve = Cubic(0.16, 1.0, 0.3, 1.0);

  SiqueSheetDepthController? _depthController;
  Object? _depthToken;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  TickerFuture didPush() {
    final result = super.didPush();
    final navCtx = navigator?.context;
    final anim = animation;
    if (navCtx != null &&
        anim != null &&
        !MediaQuery.disableAnimationsOf(navCtx)) {
      final controller = SiqueSheetDepthScope.readOf(navCtx);
      if (controller != null) {
        _depthController = controller;
        _depthToken = controller.register(anim);
      }
    }
    return result;
  }

  @override
  void dispose() {
    final token = _depthToken;
    final controller = _depthController;
    _depthToken = null;
    _depthController = null;
    if (token != null && controller != null) {
      controller.unregister(token);
    }
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return SiqueSheetDepthHost(child: builder(context));
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, inner) {
            final rawT = animation.value.clamp(0.0, 1.0);
            if (rawT >= 0.999) {
              return inner!;
            }
            final isReverse = animation.status == AnimationStatus.reverse;
            final curve =
                isReverse ? Curves.easeInCubic.flipped : _forwardCurve;
            final t = curve.transform(rawT).clamp(0.0, 1.0);
            final dy = constraints.maxHeight * 0.08 * (1.0 - t);
            final scale = 0.975 + 0.025 * t;
            final radius = 28.0 * (1.0 - t);
            final opacity = isReverse ? t : (rawT / 0.42).clamp(0.0, 1.0);

            return Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.16 * t),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topCenter,
                    child: Opacity(
                      opacity: opacity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(radius),
                        ),
                        child: inner!,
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
}

/// Theme-level [PageTransitionsBuilder] applying Sique's horizontal slide + fade.
class SiquePageTransitionsBuilder extends PageTransitionsBuilder {
  const SiquePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SiquePageRoute._buildHorizontalSlide(context, animation, child);
  }
}
