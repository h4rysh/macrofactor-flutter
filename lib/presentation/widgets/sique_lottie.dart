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
    this.semanticLabel,
    this.fallback,
  });

  static const String checkinCalibrated =
      'assets/lottie/checkin_calibrated.json';
  static const String goalMilestoneTrophy =
      'assets/lottie/goal_milestone_trophy.json';
  static const String emptyPlatePulse = 'assets/lottie/empty_plate_pulse.json';

  static const List<String> allAssets = [
    checkinCalibrated,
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
  final String? semanticLabel;
  final Widget? fallback;

  @override
  State<SiqueLottie> createState() => _SiqueLottieState();
}

class _SiqueLottieState extends State<SiqueLottie>
    with SingleTickerProviderStateMixin {
  AnimationController? _settledController;

  AnimationController _ensureSettledController() {
    return _settledController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _settledController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTestBinding =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final shouldAnimate = !disableAnimations && !isTestBinding;
    final shouldRepeat = widget.repeat && shouldAnimate;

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
          : null;
      final cached = SiqueLottie._cache[widget.assetPath];
      final Widget anim = cached != null
          ? Lottie(
              composition: cached,
              controller: settledCtrl,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              animate: shouldAnimate,
              repeat: shouldRepeat,
              addRepaintBoundary: false,
              delegates: delegates,
            )
          : Lottie.asset(
              widget.assetPath,
              controller: settledCtrl,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              animate: shouldAnimate,
              repeat: shouldRepeat,
              addRepaintBoundary: false,
              delegates: delegates,
              errorBuilder: (_, __, ___) =>
                  widget.fallback ??
                  SizedBox(width: widget.size, height: widget.size),
            );

      content = RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: anim,
        ),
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
            ValueDelegate.strokeColor(const ['pulse_ring', '**'],
                value: sc.accent),
            ValueDelegate.color(const ['calibrated_disc', '**'],
                value: sc.success),
            ValueDelegate.strokeColor(const ['calibrated_check', '**'],
                value: sc.buttonText),
          ],
        ),
      SiqueLottie.goalMilestoneTrophy => LottieDelegates(
          values: [
            ValueDelegate.strokeColor(const ['milestone_halo', '**'],
                value: sc.success),
            ValueDelegate.color(const ['trophy_group', '**'], value: sc.accent),
          ],
        ),
      SiqueLottie.emptyPlatePulse => LottieDelegates(
          values: [
            ValueDelegate.strokeColor(const ['plate_outer', '**'],
                value: sc.textMuted),
            ValueDelegate.strokeColor(const ['plate_inner', '**'],
                value: sc.accent),
            ValueDelegate.strokeColor(const ['plate_plus', '**'],
                value: sc.textMuted),
          ],
        ),
      _ => const LottieDelegates(),
    };
  }
}
