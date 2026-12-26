import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Floating toast bottom margin when displayed on root tabs with the
/// floating bottom navigation dock (`extendBody: true`).
const double kSiqueDockSnackBarBottomMargin = 92.0;

/// Floating toast bottom margin on pushed full-screen routes without the dock.
const double kSiqueStandardSnackBarBottomMargin = 16.0;

const int _kMaxVisibleToasts = 3;

class _SiqueToastEntry {
  _SiqueToastEntry({
    required this.id,
    required this.message,
    required this.aboveDock,
    required this.duration,
    this.action,
    this.backgroundColor,
    this.content,
  });

  final int id;
  final String message;
  final bool aboveDock;
  final Duration duration;
  final SnackBarAction? action;
  final Color? backgroundColor;
  final Widget? content;
}

class _SiqueToastStackManager {
  static final _SiqueToastStackManager instance = _SiqueToastStackManager();

  final List<_SiqueToastEntry> _entries = <_SiqueToastEntry>[];
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);
  OverlayEntry? _overlayEntry;
  OverlayState? _overlayState;
  int _nextId = 1;

  void show(
    BuildContext context, {
    required String message,
    required bool aboveDock,
    required Duration duration,
    SnackBarAction? action,
    Color? backgroundColor,
    Widget? content,
    OverlayState? overlay,
  }) {
    final effectiveOverlay = (overlay != null && overlay.mounted)
        ? overlay
        : Overlay.maybeOf(context, rootOverlay: true);
    if (effectiveOverlay == null) return;

    if (_overlayState != effectiveOverlay || !effectiveOverlay.mounted) {
      _removeOverlayOnly();
      _entries.clear();
      _overlayState = effectiveOverlay;
    }

    final entry = _SiqueToastEntry(
      id: _nextId++,
      message: message,
      aboveDock: aboveDock,
      duration: duration,
      action: action,
      backgroundColor: backgroundColor,
      content: content,
    );

    _entries.add(entry);
    while (_entries.length > _kMaxVisibleToasts) {
      _entries.removeAt(0);
    }

    if (_overlayEntry == null) {
      _overlayEntry = OverlayEntry(
        builder: (overlayContext) => _SiqueToastStackOverlay(
          revision: _revision,
          entries: _entries,
          onDismiss: dismiss,
          onOverlayDisposed: _handleOverlayDisposed,
        ),
      );
      effectiveOverlay.insert(_overlayEntry!);
    }

    _revision.value++;
  }

  void dismiss(int id) {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    _entries.removeAt(idx);

    if (_entries.isEmpty) {
      _removeOverlayOnly();
    } else {
      _revision.value++;
    }
  }

  void dismissAll() {
    _entries.clear();
    _removeOverlayOnly();
  }

  void _handleOverlayDisposed() {
    _entries.clear();
    _overlayEntry = null;
    _overlayState = null;
  }

  void _removeOverlayOnly() {
    final entry = _overlayEntry;
    _overlayEntry = null;
    _overlayState = null;
    if (entry != null) {
      try {
        entry.remove();
      } catch (_) {
        // Overlay may already be disposed during route/test teardown.
      }
    }
  }
}

/// Dismisses all active Sique stacked toasts and clears overlay state.
void dismissSiqueSnackBars() {
  _SiqueToastStackManager.instance.dismissAll();
}

/// Resets the toast stack overlay state cleanly during widget test teardown.
@visibleForTesting
void resetSiqueToastStackForTesting() {
  _SiqueToastStackManager.instance.dismissAll();
}

/// Shared floating toast helper preserving the `showSiqueSnackBar` signature.
///
/// Renders up to 3 simultaneous stacked toasts via an [OverlayEntry] manager
/// with depth scaling, swipe-to-dismiss, action button support, dock-safe
/// bottom margin (`92dp` on root tabs, `16dp` on pushed routes), and
/// `accessibleNavigationOf` 6s minimum duration.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showSiqueSnackBar(
  BuildContext context,
  String message, {
  bool aboveDock = false,
  SnackBarAction? action,
  Duration? duration,
  Color? backgroundColor,
  Widget? content,
  OverlayState? overlay,
}) {
  if (!context.mounted) return null;
  final accessibleNav = MediaQuery.accessibleNavigationOf(context);
  final baseDuration = duration ??
      (action != null || accessibleNav
          ? const Duration(seconds: 6)
          : const Duration(seconds: 3));
  final effectiveDuration =
      accessibleNav && baseDuration < const Duration(seconds: 6)
          ? const Duration(seconds: 6)
          : baseDuration;

  final effectiveOverlay = (overlay != null && overlay.mounted)
      ? overlay
      : (Overlay.maybeOf(context, rootOverlay: true) ??
          Navigator.maybeOf(context, rootNavigator: true)?.overlay ??
          Navigator.maybeOf(context)?.overlay);
  if (effectiveOverlay != null) {
    _SiqueToastStackManager.instance.show(
      context,
      message: message,
      aboveDock: aboveDock,
      duration: effectiveDuration,
      action: action,
      backgroundColor: backgroundColor,
      content: content,
      overlay: effectiveOverlay,
    );
    return null;
  }

  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return null;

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

class _SiqueToastStackOverlay extends StatefulWidget {
  const _SiqueToastStackOverlay({
    required this.revision,
    required this.entries,
    required this.onDismiss,
    required this.onOverlayDisposed,
  });

  final ValueNotifier<int> revision;
  final List<_SiqueToastEntry> entries;
  final ValueChanged<int> onDismiss;
  final VoidCallback onOverlayDisposed;

  @override
  State<_SiqueToastStackOverlay> createState() =>
      _SiqueToastStackOverlayState();
}

class _SiqueToastStackOverlayState extends State<_SiqueToastStackOverlay> {
  @override
  void dispose() {
    widget.onOverlayDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ValueListenableBuilder<int>(
      valueListenable: widget.revision,
      builder: (context, _, __) {
        final entries = List<_SiqueToastEntry>.of(widget.entries);
        if (entries.isEmpty) return const SizedBox.shrink();

        final frontEntry = entries.last;
        final baseBottom = (frontEntry.aboveDock
                ? kSiqueDockSnackBarBottomMargin
                : kSiqueStandardSnackBarBottomMargin) +
            bottomInset;

        return Positioned(
          key: const Key('sique_toast_stack'),
          left: 16,
          right: 16,
          bottom: baseBottom,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              for (var i = 0; i < entries.length; i++)
                _buildToastItem(
                  entries[i],
                  depth: entries.length - 1 - i,
                  disableAnimations: disableAnimations,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildToastItem(
    _SiqueToastEntry entry, {
    required int depth,
    required bool disableAnimations,
  }) {
    final entryId = entry.id;
    return _SiqueToastItem(
      key: ValueKey('sique_toast_item_$entryId'),
      entry: entry,
      depth: depth,
      disableAnimations: disableAnimations,
      onDismiss: () => widget.onDismiss(entryId),
    );
  }
}

class _SiqueToastItem extends StatefulWidget {
  const _SiqueToastItem({
    super.key,
    required this.entry,
    required this.depth,
    required this.disableAnimations,
    required this.onDismiss,
  });

  final _SiqueToastEntry entry;
  final int depth;
  final bool disableAnimations;
  final VoidCallback onDismiss;

  @override
  State<_SiqueToastItem> createState() => _SiqueToastItemState();
}

class _SiqueToastItemState extends State<_SiqueToastItem> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.entry.duration, widget.onDismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final depth = widget.depth;
    final translateY = -(depth * 10.0);
    final scale = (1.0 - depth * 0.04).clamp(0.88, 1.0);
    final opacity = (1.0 - depth * 0.14).clamp(0.65, 1.0);
    final animDuration =
        widget.disableAnimations ? Duration.zero : AppMotion.fast;

    final card = SiqueToastCard(
      key: ValueKey('sique_toast_${entry.id}'),
      message: entry.message,
      bottomMargin: entry.aboveDock
          ? kSiqueDockSnackBarBottomMargin
          : kSiqueStandardSnackBarBottomMargin,
      isLiveRegion: depth == 0,
      backgroundColor: entry.backgroundColor,
      content: entry.content,
      action: entry.action,
      onActionTriggered: () {
        entry.action?.onPressed();
        widget.onDismiss();
      },
    );

    final dismissible = Dismissible(
      key: ValueKey('sique_toast_dismiss_${entry.id}'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => widget.onDismiss(),
      child: card,
    );

    final interactive = depth == 0
        ? dismissible
        : ExcludeSemantics(
            child: IgnorePointer(child: dismissible),
          );

    return AnimatedContainer(
      duration: animDuration,
      curve: AppMotion.easeOut,
      transform: Matrix4.translationValues(0.0, translateY, 0.0),
      child: AnimatedScale(
        duration: animDuration,
        curve: AppMotion.easeOut,
        scale: scale,
        child: AnimatedOpacity(
          duration: animDuration,
          curve: AppMotion.easeOut,
          opacity: opacity,
          child: interactive,
        ),
      ),
    );
  }
}

/// Visual floating toast card rendered inside the Sique toast stack overlay.
class SiqueToastCard extends StatelessWidget {
  const SiqueToastCard({
    super.key,
    required this.message,
    required this.bottomMargin,
    this.isLiveRegion = true,
    this.backgroundColor,
    this.content,
    this.action,
    this.onActionTriggered,
  });

  final String message;
  final double bottomMargin;
  final bool isLiveRegion;
  final Color? backgroundColor;
  final Widget? content;
  final SnackBarAction? action;
  final VoidCallback? onActionTriggered;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final surfaceColor = backgroundColor ?? sc.cardElevated;
    final textColor = backgroundColor != null
        ? (ThemeData.estimateBrightnessForColor(backgroundColor!) ==
                Brightness.dark
            ? SiqueColors.dark.textPrimary
            : SiqueColors.light.textPrimary)
        : sc.textPrimary;
    final actionColor = action?.textColor ?? sc.activeBlueText;

    return Semantics(
      liveRegion: isLiveRegion,
      container: true,
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            action != null ? 8 : 16,
            12,
          ),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(color: sc.cardBorder, width: 1.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.28
                      : 0.10,
                ),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: sc.cardShadow,
                blurRadius: 20,
                spreadRadius: -2,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                  child: content ?? Text(message),
                ),
              ),
              if (action != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: actionColor,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    splashFactory: NoSplash.splashFactory,
                  ),
                  onPressed: onActionTriggered,
                  child: Text(
                    action!.label,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
