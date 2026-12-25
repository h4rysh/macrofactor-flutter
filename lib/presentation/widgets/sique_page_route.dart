import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';

/// Unified Sique route transition grammar replacing stock iOS Cupertino pushes.
///
/// - [SiquePageRoute.push]: crisp `16px` horizontal slide + fade (`240ms`, `easeOut`).
/// - [SiquePageRoute.modal]: gentle `24px` vertical rise + fade (`240ms`, `easeOut`).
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

  static Widget _buildHorizontalSlide(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.easeOut,
      reverseCurve: Curves.easeInCubic,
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
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.easeOut,
      reverseCurve: Curves.easeInCubic,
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
