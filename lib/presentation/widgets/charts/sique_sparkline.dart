import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Shared smooth cubic Bézier sparkline with Stitch v2 `sparklineDraw`
/// (`900ms`, `stitchEaseOut`) and optional endpoint dot.
///
/// Respects [MediaQuery.disableAnimationsOf].
class SiqueSparkline extends StatefulWidget {
  const SiqueSparkline({
    super.key,
    required this.values,
    required this.color,
    this.strokeWidth = 2.2,
    this.height = 36.0,
    this.showEndDot = true,
    this.showAreaFill = false,
    this.semanticLabel,
  });

  final List<double> values;
  final Color color;
  final double strokeWidth;
  final double height;
  final bool showEndDot;
  final bool showAreaFill;
  final String? semanticLabel;

  @override
  State<SiqueSparkline> createState() => _SiqueSparklineState();
}

class _SiqueSparklineState extends State<SiqueSparkline>
    with TickerProviderStateMixin {
  late final AnimationController _revealController;
  late final AnimationController _morphController;
  late final CurvedAnimation _revealCurve;
  late final CurvedAnimation _morphCurve;
  List<double> _fromValues = const [];
  List<double> _toValues = const [];
  bool _hasRevealed = false;

  @override
  void initState() {
    super.initState();
    _fromValues = widget.values;
    _toValues = widget.values;
    _revealController = AnimationController(
      vsync: this,
      duration: AppMotion.sparklineDraw,
    );
    _revealCurve = CurvedAnimation(
      parent: _revealController,
      curve: AppMotion.easeOut,
    );
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    );
    _morphCurve = CurvedAnimation(
      parent: _morphController,
      curve: AppMotion.easeInOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _hasRevealed = true;
      _revealController.value = 1.0;
      _morphController.value = 1.0;
    } else if (!_hasRevealed) {
      _hasRevealed = true;
      _revealController.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant SiqueSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.values, widget.values)) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _fromValues = widget.values;
        _toValues = widget.values;
        _morphController.value = 1.0;
      } else {
        _fromValues =
            _interpolateValues(_fromValues, _toValues, _morphCurve.value);
        _toValues = widget.values;
        _morphController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _revealCurve.dispose();
    _morphCurve.dispose();
    _revealController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  static List<double> _resample(List<double> source, int targetCount) {
    if (source.isEmpty) return List<double>.filled(targetCount, 0.0);
    if (source.length == 1) return List<double>.filled(targetCount, source[0]);
    if (source.length == targetCount) return source;
    return List<double>.generate(targetCount, (i) {
      final pos = (i / (targetCount - 1)) * (source.length - 1);
      final lo = pos.floor();
      final hi = pos.ceil();
      final t = pos - lo;
      return source[lo] + (source[hi] - source[lo]) * t;
    });
  }

  static List<double> _interpolateValues(
    List<double> from,
    List<double> to,
    double t,
  ) {
    if (t >= 0.999 || to.isEmpty) return to;
    if (from.isEmpty) return to;
    final count = math.max(from.length, to.length);
    final a = _resample(from, count);
    final b = _resample(to, count);
    return List<double>.generate(count, (i) => a[i] + (b[i] - a[i]) * t);
  }

  @override
  Widget build(BuildContext context) {
    final chart = SizedBox(
      height: widget.height,
      width: double.infinity,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_revealController, _morphController]),
          builder: (context, _) {
            final currentValues = _morphController.isCompleted
                ? _toValues
                : _interpolateValues(_fromValues, _toValues, _morphCurve.value);
            return CustomPaint(
              painter: _SiqueSparklinePainter(
                values: currentValues,
                color: widget.color,
                strokeWidth: widget.strokeWidth,
                progress: _revealCurve.value,
                showEndDot: widget.showEndDot,
                showAreaFill: widget.showAreaFill,
              ),
            );
          },
        ),
      ),
    );

    if (widget.semanticLabel != null) {
      return Semantics(
        label: widget.semanticLabel,
        child: ExcludeSemantics(child: chart),
      );
    }
    return ExcludeSemantics(child: chart);
  }
}

class _SiqueSparklinePainter extends CustomPainter {
  _SiqueSparklinePainter({
    required this.values,
    required this.color,
    required this.strokeWidth,
    required this.progress,
    required this.showEndDot,
    required this.showAreaFill,
  });

  final List<double> values;
  final Color color;
  final double strokeWidth;
  final double progress;
  final bool showEndDot;
  final bool showAreaFill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final padY = math.max(strokeWidth + 1.5, 4.0);
    final padX = showEndDot ? 4.5 : strokeWidth;
    final usableW = math.max(1.0, size.width - padX * 2);
    final usableH = math.max(1.0, size.height - padY * 2);

    final pts = <Offset>[];
    if (values.isEmpty) {
      final y = size.height / 2;
      pts.add(Offset(padX, y));
      pts.add(Offset(size.width - padX, y));
    } else if (values.length == 1) {
      final y = size.height / 2;
      pts.add(Offset(padX, y));
      pts.add(Offset(size.width - padX, y));
    } else {
      final minV = values.reduce(math.min);
      final maxV = values.reduce(math.max);
      final range = math.max(maxV - minV, 1e-6);
      final flat = (maxV - minV).abs() < 1e-6;
      for (int i = 0; i < values.length; i++) {
        final x = padX + (i / (values.length - 1)) * usableW;
        final normalized = flat ? 0.5 : (values[i] - minV) / range;
        final y = padY + (1.0 - normalized) * usableH;
        pts.add(Offset(x, y));
      }
    }

    // Build smooth cubic Bézier path (Catmull-Rom-style midpoint control pts).
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final clampedProgress = progress.clamp(0.0, 1.0);
    final Path extracted;
    Offset? endPoint;
    if (clampedProgress >= 0.999) {
      extracted = path;
      endPoint = pts.last;
    } else {
      final metrics = path.computeMetrics().toList();
      if (metrics.isEmpty) return;
      final metric = metrics.first;
      final drawLen = metric.length * clampedProgress;
      extracted = metric.extractPath(0.0, drawLen);
      endPoint =
          drawLen > 0 ? metric.getTangentForOffset(drawLen)?.position : null;
    }

    if (showAreaFill && endPoint != null) {
      final area = Path.from(extracted)
        ..lineTo(endPoint.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.16),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(area, fillPaint);
    }

    canvas.drawPath(extracted, linePaint);

    if (showEndDot && endPoint != null) {
      canvas.drawCircle(
        endPoint,
        strokeWidth + 1.4,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SiqueSparklinePainter oldDelegate) {
    return !listEquals(oldDelegate.values, values) ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.progress != progress ||
        oldDelegate.showEndDot != showEndDot ||
        oldDelegate.showAreaFill != showAreaFill;
  }
}
