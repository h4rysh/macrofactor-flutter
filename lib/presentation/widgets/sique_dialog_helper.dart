import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Shared dialog helper using a crisp `0.94 -> 1.0` scale + fade entrance
/// over [AppMotion.fast] (instant under [MediaQuery.disableAnimationsOf]).
Future<T?> showSiqueDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  String? barrierLabel,
  Color barrierColor = const Color(0x80000000),
  bool useRootNavigator = true,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel:
        barrierLabel ??
        MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor,
    useRootNavigator: useRootNavigator,
    transitionDuration: disableAnimations ? Duration.zero : AppMotion.fast,
    pageBuilder: (dialogContext, _, __) => builder(dialogContext),
    transitionBuilder: (dialogContext, animation, _, child) {
      if (disableAnimations) return child;
      final curved = animation.drive(
        CurveTween(curve: AppMotion.stitchEaseOut),
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
