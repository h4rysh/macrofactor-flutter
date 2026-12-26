import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Precision horizontal vernier dial for tactile weight selection.
///
/// Uses a fixed-viewport [CustomPainter] synchronized to a horizontal
/// [SingleChildScrollView] so ranges like `20.0–350.0 kg` or `44.1–771.6 lb`
/// render at 60/120fps with visible-range culling and zero per-tick widget
/// allocations.
class SiqueWeightRuler extends StatefulWidget {
  const SiqueWeightRuler({
    super.key,
    required this.value,
    required this.minValue,
    required this.maxValue,
    required this.unitLabel,
    required this.onChanged,
    this.tickSpacing = 12.0,
  });

  final double value;
  final double minValue;
  final double maxValue;
  final String unitLabel;
  final ValueChanged<double> onChanged;
  final double tickSpacing;

  @override
  State<SiqueWeightRuler> createState() => _SiqueWeightRulerState();
}

class _SiqueWeightRulerState extends State<SiqueWeightRuler> {
  static const double _rulerHeight = 68.0;
  static const double _edgeFadeWidth = 44.0;
  static const double _snapEpsilon = 0.5;

  late ScrollController _scrollController;
  late int _minTenths;
  late int _maxTenths;
  late int _lastReportedTenth;
  late int _lastHapticTenth;

  bool _isExternalSync = false;
  int _snapToken = 0;
  int? _activeSnapToken;

  bool get _isSnapping => _activeSnapToken != null;

  int get _totalSteps => (_maxTenths - _minTenths).clamp(0, 100000);

  int _toClampedTenth(double val) =>
      (val * 10).round().clamp(_minTenths, _maxTenths);

  double _offsetForTenth(int tenth) =>
      (tenth.clamp(_minTenths, _maxTenths) - _minTenths) * widget.tickSpacing;

  @override
  void initState() {
    super.initState();
    _minTenths = (widget.minValue * 10).round();
    _maxTenths = (widget.maxValue * 10).round();
    final initialTenth = _toClampedTenth(widget.value);
    _lastReportedTenth = initialTenth;
    _lastHapticTenth = initialTenth;
    _scrollController = ScrollController(
      initialScrollOffset: _offsetForTenth(initialTenth),
    );
  }

  @override
  void didUpdateWidget(covariant SiqueWeightRuler oldWidget) {
    super.didUpdateWidget(oldWidget);
    final boundsChanged =
        oldWidget.minValue != widget.minValue ||
        oldWidget.maxValue != widget.maxValue ||
        oldWidget.tickSpacing != widget.tickSpacing;

    if (boundsChanged) {
      _minTenths = (widget.minValue * 10).round();
      _maxTenths = (widget.maxValue * 10).round();
    }

    final nextTenth = _toClampedTenth(widget.value);
    if (boundsChanged || nextTenth != _lastReportedTenth) {
      _syncToTenth(nextTenth);
    }
  }

  void _syncToTenth(int tenth) {
    _lastReportedTenth = tenth;
    _lastHapticTenth = tenth;
    _snapToken++;
    _activeSnapToken = null;

    if (!_scrollController.hasClients) {
      return;
    }

    final targetOffset = _offsetForTenth(tenth);
    if ((_scrollController.offset - targetOffset).abs() < _snapEpsilon) {
      return;
    }

    _isExternalSync = true;
    try {
      _scrollController.jumpTo(targetOffset);
    } finally {
      _isExternalSync = false;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool _crossedWholeUnit(int previousTenth, int currentTenth) {
    if (previousTenth == currentTenth) return false;
    if (currentTenth % 10 == 0) return true;
    final low = previousTenth < currentTenth ? previousTenth : currentTenth;
    final high = previousTenth < currentTenth ? currentTenth : previousTenth;
    final firstMultipleAboveLow = ((low ~/ 10) + 1) * 10;
    return firstMultipleAboveLow < high;
  }

  void _handleScrollUpdate(double offset) {
    if (_isExternalSync || _isSnapping) return;

    final rawStep = (offset / widget.tickSpacing).round().clamp(0, _totalSteps);
    final currentTenth = _minTenths + rawStep;

    if (currentTenth != _lastHapticTenth) {
      final isMajor =
          currentTenth % 10 == 0 ||
          _crossedWholeUnit(_lastHapticTenth, currentTenth);
      final isIncreasing = currentTenth > _lastHapticTenth;
      final dirRate = isIncreasing ? 1.03 : 0.96;
      if (isMajor) {
        AppFeedback.playPair(
          haptic: SiqueHaptic.thresholdSnap,
          sound: SiqueSound.tick,
          rate: dirRate,
        );
      } else {
        AppFeedback.playPair(
          haptic: SiqueHaptic.detent,
          sound: SiqueSound.detent,
          rate: dirRate,
        );
      }
      _lastHapticTenth = currentTenth;
    }

    if (currentTenth != _lastReportedTenth) {
      _lastReportedTenth = currentTenth;
      widget.onChanged(currentTenth / 10.0);
    }
  }

  void _handleScrollEnd(double offset) {
    if (_isExternalSync || _isSnapping || !_scrollController.hasClients) {
      return;
    }

    final nearestStep = (offset / widget.tickSpacing).round().clamp(
      0,
      _totalSteps,
    );
    final nearestTenth = _minTenths + nearestStep;
    final targetOffset = nearestStep * widget.tickSpacing;

    if (nearestTenth != _lastReportedTenth) {
      _lastReportedTenth = nearestTenth;
      _lastHapticTenth = nearestTenth;
      widget.onChanged(nearestTenth / 10.0);
    }

    if ((offset - targetOffset).abs() < _snapEpsilon) {
      return;
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _snapToken++;
      _activeSnapToken = null;
      _isExternalSync = true;
      try {
        _scrollController.jumpTo(targetOffset);
      } finally {
        _isExternalSync = false;
      }
      return;
    }

    final token = ++_snapToken;
    _activeSnapToken = token;
    _scrollController
        .animateTo(
          targetOffset,
          duration: AppMotion.micro,
          curve: AppMotion.easeOut,
        )
        .whenComplete(() {
          if (mounted && _activeSnapToken == token) {
            _activeSnapToken = null;
          }
        });
  }

  void _stepBy(int deltaTenths) {
    final nextTenth = (_lastReportedTenth + deltaTenths).clamp(
      _minTenths,
      _maxTenths,
    );
    if (nextTenth == _lastReportedTenth) return;

    final isMajor =
        nextTenth % 10 == 0 || _crossedWholeUnit(_lastReportedTenth, nextTenth);
    final dirRate = deltaTenths > 0 ? 1.03 : 0.96;
    if (isMajor) {
      AppFeedback.playPair(
        haptic: SiqueHaptic.thresholdSnap,
        sound: SiqueSound.tick,
        rate: dirRate,
      );
    } else {
      AppFeedback.playPair(
        haptic: SiqueHaptic.detent,
        sound: SiqueSound.detent,
        rate: dirRate,
      );
    }

    _lastReportedTenth = nextTenth;
    _lastHapticTenth = nextTenth;
    widget.onChanged(nextTenth / 10.0);

    if (!_scrollController.hasClients) return;
    final targetOffset = _offsetForTenth(nextTenth);
    if (MediaQuery.disableAnimationsOf(context)) {
      _snapToken++;
      _activeSnapToken = null;
      _isExternalSync = true;
      try {
        _scrollController.jumpTo(targetOffset);
      } finally {
        _isExternalSync = false;
      }
    } else {
      final token = ++_snapToken;
      _activeSnapToken = token;
      _scrollController
          .animateTo(
            targetOffset,
            duration: AppMotion.micro,
            curve: AppMotion.easeOut,
          )
          .whenComplete(() {
            if (mounted && _activeSnapToken == token) {
              _activeSnapToken = null;
            }
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final clampedTenth = _toClampedTenth(widget.value);
    final increasedTenth = (clampedTenth + 1).clamp(_minTenths, _maxTenths);
    final decreasedTenth = (clampedTenth - 1).clamp(_minTenths, _maxTenths);
    final fadeColor = sc.cardSurface;
    final textScaler = MediaQuery.textScalerOf(context);

    return Semantics(
      slider: true,
      label: 'Scale weight dial',
      value: '${(clampedTenth / 10.0).toStringAsFixed(1)} ${widget.unitLabel}',
      increasedValue:
          '${(increasedTenth / 10.0).toStringAsFixed(1)} ${widget.unitLabel}',
      decreasedValue:
          '${(decreasedTenth / 10.0).toStringAsFixed(1)} ${widget.unitLabel}',
      onIncrease: () => _stepBy(1),
      onDecrease: () => _stepBy(-1),
      child: RepaintBoundary(
        child: SizedBox(
          height: _rulerHeight,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final trackWidth =
                  viewportWidth + _totalSteps * widget.tickSpacing;
              final initialOffset = _offsetForTenth(clampedTenth);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Fixed-viewport culled tick painter driven directly by scroll offset.
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _WeightRulerPainter(
                        scrollController: _scrollController,
                        initialOffset: initialOffset,
                        minTenths: _minTenths,
                        totalSteps: _totalSteps,
                        tickSpacing: widget.tickSpacing,
                        viewportWidth: viewportWidth,
                        minorTickColor: sc.textMuted.withValues(alpha: 0.45),
                        mediumTickColor: sc.textSecondary,
                        majorTickColor: sc.textPrimary,
                        labelColor: sc.textSecondary,
                        textScaler: textScaler,
                      ),
                    ),
                  ),

                  // Scrollable gesture layer with zero per-tick child widgets.
                  NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification.depth != 0) return false;
                      if (notification is ScrollUpdateNotification) {
                        _handleScrollUpdate(notification.metrics.pixels);
                      } else if (notification is ScrollEndNotification) {
                        _handleScrollEnd(notification.metrics.pixels);
                      }
                      return false;
                    },
                    child: Semantics(
                      label: 'Weight selector ruler',
                      value:
                          '${(_lastReportedTenth / 10.0).toStringAsFixed(1)} ${widget.unitLabel}',
                      slider: true,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: SizedBox(
                          width: trackWidth,
                          height: _rulerHeight,
                        ),
                      ),
                    ),
                  ),

                  // Left edge fade blending into card surface.
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: _edgeFadeWidth,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              fadeColor,
                              fadeColor.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Right edge fade blending into card surface.
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: _edgeFadeWidth,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              fadeColor,
                              fadeColor.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Fixed center Vitality Coral hairline needle.
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _CenterNeedlePainter(color: sc.accent),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WeightRulerPainter extends CustomPainter {
  _WeightRulerPainter({
    required this.scrollController,
    required this.initialOffset,
    required this.minTenths,
    required this.totalSteps,
    required this.tickSpacing,
    required this.viewportWidth,
    required this.minorTickColor,
    required this.mediumTickColor,
    required this.majorTickColor,
    required this.labelColor,
    required this.textScaler,
  }) : super(repaint: scrollController);

  final ScrollController scrollController;
  final double initialOffset;
  final int minTenths;
  final int totalSteps;
  final double tickSpacing;
  final double viewportWidth;
  final Color minorTickColor;
  final Color mediumTickColor;
  final Color majorTickColor;
  final Color labelColor;
  final TextScaler textScaler;

  static const double _overscan = 48.0;
  static const double _minorTickHeight = 11.0;
  static const double _mediumTickHeight = 19.0;
  static const double _majorTickHeight = 27.0;
  static const double _bottomInset = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || totalSteps < 0) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final offset = scrollController.hasClients
        ? scrollController.offset
        : initialOffset;
    final halfWidth = viewportWidth / 2;
    final baselineY = size.height - _bottomInset;

    final startStep = ((offset - halfWidth - _overscan) / tickSpacing)
        .floor()
        .clamp(0, totalSteps);
    final endStep = ((offset + halfWidth + _overscan) / tickSpacing)
        .ceil()
        .clamp(0, totalSteps);

    final minorPaint = Paint()
      ..color = minorTickColor
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    final mediumPaint = Paint()
      ..color = mediumTickColor
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    final majorPaint = Paint()
      ..color = majorTickColor
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final labelStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: labelColor,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    );

    for (var step = startStep; step <= endStep; step++) {
      final tenth = minTenths + step;
      final x = halfWidth + step * tickSpacing - offset;
      final mod = tenth % 10;

      if (mod == 0) {
        canvas.drawLine(
          Offset(x, baselineY),
          Offset(x, baselineY - _majorTickHeight),
          majorPaint,
        );
        textPainter.text = TextSpan(text: '${tenth ~/ 10}', style: labelStyle);
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(
            x - textPainter.width / 2,
            baselineY - _majorTickHeight - textPainter.height - 4.0,
          ),
        );
      } else if (mod == 5) {
        canvas.drawLine(
          Offset(x, baselineY),
          Offset(x, baselineY - _mediumTickHeight),
          mediumPaint,
        );
      } else {
        canvas.drawLine(
          Offset(x, baselineY),
          Offset(x, baselineY - _minorTickHeight),
          minorPaint,
        );
      }
    }

    textPainter.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WeightRulerPainter oldDelegate) {
    return oldDelegate.minTenths != minTenths ||
        oldDelegate.totalSteps != totalSteps ||
        oldDelegate.tickSpacing != tickSpacing ||
        oldDelegate.viewportWidth != viewportWidth ||
        oldDelegate.minorTickColor != minorTickColor ||
        oldDelegate.mediumTickColor != mediumTickColor ||
        oldDelegate.majorTickColor != majorTickColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.textScaler != textScaler;
  }
}

class _CenterNeedlePainter extends CustomPainter {
  const _CenterNeedlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final baselineY = size.height - 8.0;
    final needlePaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(centerX, baselineY + 2.0),
      Offset(centerX, baselineY - 34.0),
      needlePaint,
    );

    canvas.drawCircle(
      Offset(centerX, baselineY - 36.0),
      2.5,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CenterNeedlePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
