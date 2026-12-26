import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_sounds.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';

/// Shared modal bottom sheet helper enforcing Sique's unified
/// [AppMotion.sheetAnimationStyle], safe-area defaults, and global 3D page
/// depth recession via [SiqueSheetDepthScope].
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
  void Function(Object token)? onTokenRegistered,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final localizations = MaterialLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final route = ModalBottomSheetRoute<T>(
    builder: builder,
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    barrierLabel: localizations.scrimLabel,
    barrierOnTapHint: localizations.scrimOnTapHint(
      localizations.bottomSheetLabel,
    ),
    modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: useSafeArea,
    backgroundColor: backgroundColor,
    shape: shape,
    clipBehavior: clipBehavior,
    constraints: constraints,
    sheetAnimationStyle: disableAnimations
        ? AnimationStyle.noAnimation
        : AppMotion.sheetAnimationStyle,
  );

  final result = navigator.push(route);
  AppSounds.sheetOpen();
  route.completed.whenComplete(AppSounds.sheetClose);
  if (!disableAnimations) {
    final animation = route.animation;
    final depthController = SiqueSheetDepthScope.readOf(context);
    if (animation != null && depthController != null) {
      final token = depthController.register(animation);
      route.completed.whenComplete(() => depthController.unregister(token));
      onTokenRegistered?.call(token);
    }
  }
  return result;
}
