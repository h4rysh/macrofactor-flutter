import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Shared modal bottom sheet helper enforcing Sique's unified
/// [AppMotion.sheetAnimationStyle] and safe-area defaults.
Future<T?> showSiqueSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  ShapeBorder? shape,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = true,
  bool useRootNavigator = false,
  Clip? clipBehavior,
  BoxConstraints? constraints,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    backgroundColor: backgroundColor,
    shape: shape,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: useSafeArea,
    useRootNavigator: useRootNavigator,
    clipBehavior: clipBehavior,
    constraints: constraints,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : AppMotion.sheetAnimationStyle,
  );
}
