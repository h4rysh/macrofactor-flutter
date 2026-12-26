import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Thin wrapper around pure-Dart `lottie` with preloaded compositions,
/// Light/Dark [SiqueColors] token delegates, and reduced-motion / widget-test
/// safety so `pumpAndSettle()` never stalls.
class SiqueLottie extends StatefulWidget {
  const SiqueLottie({
    super.key,
    required this.assetPath,
    required this.size,
    this.repeat = false,
    this.maxRepeats,
    this.semanticLabel,
    this.fallback,
  });

  static const String checkinCalibrated =
      'assets/lottie/checkin_calibrated.json';
  static const String firstMealSpark = 'assets/lottie/first_meal_spark.json';
  static const String goalMilestoneTrophy =
      'assets/lottie/goal_milestone_trophy.json';
  static const String emptyPlatePulse = 'assets/lottie/empty_plate_pulse.json';

  static const List<String> allAssets = [
    checkinCalibrated,
    firstMealSpark,
    goalMilestoneTrophy,
    emptyPlatePulse,
  ];

  static final Map<String, LottieComposition> _cache = {};

  /// Evicts cached Lottie compositions (e.g. on `didHaveMemoryPressure`).
  static void clearCache() => _cache.clear();

  /// Preloads all Sique Lottie `.json` compositions into memory.
  /// Safe to call during startup or silently skipped when assets are absent.
  static Future<void> preloadAll() async {
    for (final path in allAssets) {
      if (_cache.containsKey(path)) continue;
      try {
        final comp = await AssetLottie(path).load();
        _cache[path] = comp;
      } catch (_) {
        // Ignore missing bundle errors in headless unit tests.
      }
    }
  }

  final String assetPath;
  final double size;
  final bool repeat;
  final int? maxRepeats;
  final String? semanticLabel;
  final Widget? fallback;

  @override
  State<SiqueLottie> createState() => _SiqueLottieState();
}

class _SiqueLottieState extends State<SiqueLottie>
    with TickerProviderStateMixin {
  AnimationController? _settledController;
  AnimationController? _cappedController;
  int _completedCycles = 0;
  int _playbackGen = 0;

  AnimationController _ensureSettledController() {
    return _settledController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1),
      value: 1.0,
    );
  }

  void _configureCappedPlayback(LottieComposition comp, {bool notify = false}) {
    final limit = widget.maxRepeats;
    if (limit == null) return;
    final created = _cappedController == null;
    final ctrl = _cappedController ??= AnimationController(vsync: this);
    if (ctrl.duration == comp.duration &&
        (ctrl.isAnimating || _completedCycles >= limit)) {
      return;
    }
    final gen = ++_playbackGen;
    ctrl.duration = comp.duration;
    if (created && notify && mounted) {
      setState(() {});
    }
    void runNext() {
      if (!mounted || gen != _playbackGen || _completedCycles >= limit) return;
      ctrl.forward(from: 0.0).whenComplete(() {
        if (!mounted || gen != _playbackGen) return;
        _completedCycles++;
        if (_completedCycles < limit) {
          runNext();
        }
      });
    }

    runNext();
  }

  void _maybeStartCachedCappedPlayback() {
    if (!mounted) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    final shouldAnimate = !disableAnimations && !isTestBinding;
    final useCapped =
        shouldAnimate && widget.repeat && widget.maxRepeats != null;
    if (!useCapped) {
      _playbackGen++;
      _cappedController?.stop();
      return;
    }
    final cached = SiqueLottie._cache[widget.assetPath];
    if (cached != null) {
      _configureCappedPlayback(cached, notify: false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeStartCachedCappedPlayback();
  }

  @override
  void didUpdateWidget(covariant SiqueLottie oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath ||
        oldWidget.maxRepeats != widget.maxRepeats ||
        oldWidget.repeat != widget.repeat) {
      _completedCycles = 0;
      _maybeStartCachedCappedPlayback();
    }
  }

  @override
  void dispose() {
    _settledController?.dispose();
    _cappedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    final shouldAnimate = !disableAnimations && !isTestBinding;
    final useCapped =
        shouldAnimate && widget.repeat && widget.maxRepeats != null;
    final shouldRepeat = widget.repeat && shouldAnimate && !useCapped;

    Widget content;
    if (!shouldAnimate && widget.fallback != null) {
      content = SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(child: widget.fallback!),
      );
    } else {
      final delegates = _buildDelegates(widget.assetPath, sc);

      final settledCtrl = (!shouldAnimate && !widget.repeat)
          ? _ensureSettledController()
          : (useCapped ? _cappedController : null);
      final cached = SiqueLottie._cache[widget.assetPath];
      final Widget anim = cached != null
          ? Lottie(
              composition: cached,
              controller: useCapped ? _cappedController : settledCtrl,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              animate: shouldAnimate && !useCapped,
              repeat: shouldRepeat,
              addRepaintBoundary: false,
              delegates: delegates,
            )
          : Lottie.asset(
              widget.assetPath,
              controller: useCapped ? _cappedController : settledCtrl,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              animate: shouldAnimate && !useCapped,
              repeat: shouldRepeat,
              addRepaintBoundary: false,
              delegates: delegates,
              onLoaded: useCapped
                  ? (comp) => _configureCappedPlayback(comp, notify: true)
                  : null,
              errorBuilder: (_, __, ___) =>
                  widget.fallback ??
                  SizedBox(width: widget.size, height: widget.size),
            );

      content = RepaintBoundary(
        child: SizedBox(width: widget.size, height: widget.size, child: anim),
      );
    }

    final label = widget.semanticLabel;
    if (label == null || label.isEmpty) {
      return ExcludeSemantics(child: content);
    }
    return Semantics(
      label: label,
      image: true,
      excludeSemantics: true,
      child: content,
    );
  }

  LottieDelegates _buildDelegates(String assetPath, SiqueColors sc) {
    return switch (assetPath) {
      SiqueLottie.checkinCalibrated => LottieDelegates(
        values: [
          ValueDelegate.strokeColor(const [
            'pulse_ring',
            '**',
          ], value: sc.accent),
          ValueDelegate.color(const [
            'calibrated_disc',
            '**',
          ], value: sc.success),
          ValueDelegate.strokeColor(const [
            'calibrated_check',
            '**',
          ], value: sc.buttonText),
        ],
      ),
      SiqueLottie.firstMealSpark => LottieDelegates(
        values: [
          ValueDelegate.color(const ['spark_star', '**'], value: sc.accent),
          ValueDelegate.strokeColor(const [
            'spark_rays',
            '**',
          ], value: sc.accentStrong),
          ValueDelegate.strokeColor(const [
            'spark_ring',
            '**',
          ], value: sc.accent),
        ],
      ),
      SiqueLottie.goalMilestoneTrophy => LottieDelegates(
        values: [
          ValueDelegate.strokeColor(const [
            'milestone_halo',
            '**',
          ], value: sc.success),
          ValueDelegate.color(const ['trophy_group', '**'], value: sc.accent),
        ],
      ),
      SiqueLottie.emptyPlatePulse => LottieDelegates(
        values: [
          ValueDelegate.strokeColor(const [
            'plate_outer',
            '**',
          ], value: sc.textMuted),
          ValueDelegate.strokeColor(const [
            'plate_inner',
            '**',
          ], value: sc.accent),
          ValueDelegate.strokeColor(const [
            'plate_plus',
            '**',
          ], value: sc.textMuted),
        ],
      ),
      _ => const LottieDelegates(),
    };
  }
}
