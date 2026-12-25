import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

class _DepthEntry {
  const _DepthEntry({
    required this.animation,
    required this.listener,
  });

  final Animation<double> animation;
  final VoidCallback listener;
}

/// Tracks active modal sheet animations and publishes the maximum clamped
/// recession progress (`0.0` → `1.0`) for [SiqueSheetDepthHost].
class SiqueSheetDepthController extends ChangeNotifier {
  final Map<Object, _DepthEntry> _entries = <Object, _DepthEntry>{};
  double _progress = 0.0;
  bool _isDisposed = false;

  /// Current maximum recession progress across all registered sheets (`0.0`..`1.0`).
  double get progress => _progress;

  /// Registers a sheet [animation] and returns an opaque token for cleanup.
  Object register(Animation<double> animation) {
    final token = Object();
    void listener() => _recompute();
    animation.addListener(listener);
    _entries[token] = _DepthEntry(animation: animation, listener: listener);
    _recompute();
    return token;
  }

  /// Unregisters a previously registered sheet [token].
  ///
  /// Removes the animation listener immediately and recomputes [progress],
  /// snapping to `0.0` when no active entries remain.
  void unregister(Object token, {bool immediate = false}) {
    final entry = _entries.remove(token);
    if (entry != null) {
      entry.animation.removeListener(entry.listener);
    }
    if (immediate && _entries.isEmpty) {
      if (_progress != 0.0) {
        _progress = 0.0;
        if (!_isDisposed) notifyListeners();
      }
      return;
    }
    _recompute();
  }

  /// Removes all active listeners and resets [progress] to `0.0`.
  void resetAll() {
    for (final entry in _entries.values) {
      entry.animation.removeListener(entry.listener);
    }
    _entries.clear();
    if (_progress != 0.0) {
      _progress = 0.0;
      if (!_isDisposed) notifyListeners();
    }
  }

  void _recompute() {
    double maxProgress = 0.0;
    for (final entry in _entries.values) {
      final value = entry.animation.value.clamp(0.0, 1.0);
      if (value > maxProgress) {
        maxProgress = value;
      }
    }
    if (maxProgress != _progress) {
      _progress = maxProgress;
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    for (final entry in _entries.values) {
      entry.animation.removeListener(entry.listener);
    }
    _entries.clear();
    super.dispose();
  }
}

/// Inherited scope exposing a [SiqueSheetDepthController].
///
/// Callers launching sheets should use [readOf] so they never subscribe to
/// frame-by-frame animation ticks.
class SiqueSheetDepthScope
    extends InheritedNotifier<SiqueSheetDepthController> {
  const SiqueSheetDepthScope({
    super.key,
    required SiqueSheetDepthController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Non-listening lookup for the nearest [SiqueSheetDepthController].
  static SiqueSheetDepthController? readOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SiqueSheetDepthScope>()?.notifier;
}

/// Recesses the wrapped page (`1.0 → 0.945`, `24px` top radius, `10px` drop,
/// subtle scrim over an opaque backdrop) while a modal sheet is open or dragged.
///
/// Uses [ListenableBuilder] with a stable keyed subtree so [child] is never
/// rebuilt or remounted during sheet animations.
class SiqueSheetDepthHost extends StatelessWidget {
  const SiqueSheetDepthHost({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = SiqueSheetDepthScope.readOf(context);
    if (controller == null) {
      return child;
    }
    return _SiqueSheetDepthBody(
      controller: controller,
      disableAnimations: MediaQuery.disableAnimationsOf(context),
      child: child,
    );
  }
}

class _SiqueSheetDepthBody extends StatefulWidget {
  const _SiqueSheetDepthBody({
    required this.controller,
    required this.disableAnimations,
    required this.child,
  });

  final SiqueSheetDepthController controller;
  final bool disableAnimations;
  final Widget child;

  @override
  State<_SiqueSheetDepthBody> createState() => _SiqueSheetDepthBodyState();
}

class _SiqueSheetDepthBodyState extends State<_SiqueSheetDepthBody> {
  final GlobalKey _innerKey = GlobalKey(debugLabel: 'SiqueSheetDepthInner');

  @override
  Widget build(BuildContext context) {
    final keyedChild = RepaintBoundary(key: _innerKey, child: widget.child);
    return ListenableBuilder(
      listenable: widget.controller,
      child: keyedChild,
      builder: (context, inner) {
        final p = widget.controller.progress.clamp(0.0, 1.0);
        if (widget.disableAnimations || p <= 0.001) {
          return inner!;
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final sc = context.sc;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: isDark ? Colors.black : sc.background,
              ),
            ),
            RepaintBoundary(
              child: Transform.translate(
                offset: Offset(0, 10.0 * p),
                child: Transform.scale(
                  scale: 1.0 - 0.055 * p,
                  alignment: Alignment.topCenter,
                  child: ClipRRect(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24.0 * p),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        inner!,
                        IgnorePointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(
                              alpha: (isDark ? 0.18 : 0.08) * p,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
