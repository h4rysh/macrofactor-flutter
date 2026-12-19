import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Shared smooth cubic Bézier sparkline with Stitch v2 `sparklineDraw`
/// (`900ms`, `stitchEaseOut`) and optional pulsing endpoint dot.
///
/// Respects [MediaQuery.disableAnimationsOf] and guards continuous pulse
/// loops under widget test bindings.
class SiqueSparkline extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration =
        disableAnimations ? Duration.zero : AppMotion.sparklineDraw;

    final chart = SizedBox(
      height: height,
      width: double.infinity,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: disableAnimations ? 1.0 : 0.0, end: 1.0),
          duration: duration,
          curve: AppMotion.stitchEaseOut,
          builder: (context, progress, _) {
            return CustomPaint(
              painter: _SiqueSparklinePainter(
                values: values,
                color: color,
                strokeWidth: strokeWidth,
                progress: progress,
                showEndDot: showEndDot,
                showAreaFill: showAreaFill,
              ),
            );
          },
        ),
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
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

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final drawLen = metric.length * progress.clamp(0.0, 1.0);
    final extracted = metric.extractPath(0.0, drawLen);

    if (showAreaFill && drawLen > 0) {
      final lastTangent = metric.getTangentForOffset(drawLen);
      if (lastTangent != null) {
        final area = Path.from(extracted)
          ..lineTo(lastTangent.position.dx, size.height)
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
    }

    canvas.drawPath(extracted, linePaint);

    if (showEndDot && drawLen > 0) {
      final tangent = metric.getTangentForOffset(drawLen);
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          strokeWidth + 1.4,
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SiqueSparklinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.progress != progress ||
        oldDelegate.showEndDot != showEndDot ||
        oldDelegate.showAreaFill != showAreaFill;
  }
}
