import 'package:flutter/material.dart';

/// Floating SnackBar bottom margin when displayed on root tabs with the
/// floating bottom navigation dock (`extendBody: true`).
const double kSiqueDockSnackBarBottomMargin = 92.0;

/// Floating SnackBar bottom margin on pushed full-screen routes without the dock.
const double kSiqueStandardSnackBarBottomMargin = 16.0;

/// Shared SnackBar helper that always deduplicates queued toasts and applies
/// dock-safe bottom margin (`92dp` on root tabs, `16dp` on pushed routes).
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showSiqueSnackBar(
  BuildContext context,
  String message, {
  bool aboveDock = false,
  SnackBarAction? action,
  Duration? duration,
  Color? backgroundColor,
  Widget? content,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return null;

  final accessibleNav = MediaQuery.accessibleNavigationOf(context);
  final baseDuration = duration ??
      (action != null || accessibleNav
          ? const Duration(seconds: 6)
          : const Duration(seconds: 3));
  final effectiveDuration =
      accessibleNav && baseDuration < const Duration(seconds: 6)
          ? const Duration(seconds: 6)
          : baseDuration;

  messenger.clearSnackBars();
  return messenger.showSnackBar(
    SnackBar(
      content: content ?? Text(message),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        aboveDock
            ? kSiqueDockSnackBarBottomMargin
            : kSiqueStandardSnackBarBottomMargin,
      ),
      duration: effectiveDuration,
      backgroundColor: backgroundColor,
      action: action,
    ),
  );
}
