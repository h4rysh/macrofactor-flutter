import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';

/// Minimal geometric plate with a subtle orbital ring for empty food log states.
class SiquePlateIllustration extends StatelessWidget {
  const SiquePlateIllustration({
    super.key,
    this.size = 88,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SiquePlatePainter(
          primaryStroke: sc.textSecondary.withValues(alpha: 0.7),
          innerStroke: sc.textMuted.withValues(alpha: 0.45),
          accentColor: sc.activeBlue,
        ),
      ),
    );
  }
}

class _SiquePlatePainter extends CustomPainter {
  const _SiquePlatePainter({
    required this.primaryStroke,
    required this.innerStroke,
    required this.accentColor,
  });

  final Color primaryStroke;
  final Color innerStroke;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.36;

    // Subtle outer orbital arc.
    final orbitPaint = Paint()
      ..color = innerStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 1.26),
      -math.pi * 0.78,
      math.pi * 1.35,
      false,
      orbitPaint,
    );

    // Outer plate rim.
    final rimPaint = Paint()
      ..color = primaryStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, rimPaint);

    // Inner plate well.
    final wellPaint = Paint()
      ..color = innerStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawCircle(center, radius * 0.64, wellPaint);

    // Orbital accent node.
    const nodeAngle = -math.pi * 0.78 + math.pi * 1.35;
    final nodeOffset = Offset(
      center.dx + math.cos(nodeAngle) * radius * 1.26,
      center.dy + math.sin(nodeAngle) * radius * 1.26,
    );
    canvas.drawCircle(
      nodeOffset,
      3.0,
      Paint()..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SiquePlatePainter oldDelegate) =>
      oldDelegate.primaryStroke != primaryStroke ||
      oldDelegate.innerStroke != innerStroke ||
      oldDelegate.accentColor != accentColor;
}

/// Calm metabolic trend curve with a today anchor dot for empty weight trend states.
class SiqueTrendWaveIllustration extends StatelessWidget {
  const SiqueTrendWaveIllustration({
    super.key,
    this.size = 84,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SizedBox(
      width: size,
      height: size * 0.65,
      child: CustomPaint(
        painter: _SiqueTrendWavePainter(
          baselineColor: sc.cardBorder,
          curveColor: sc.trendWeight,
          anchorColor: sc.activeBlue,
        ),
      ),
    );
  }
}

class _SiqueTrendWavePainter extends CustomPainter {
  const _SiqueTrendWavePainter({
    required this.baselineColor,
    required this.curveColor,
    required this.anchorColor,
  });

  final Color baselineColor;
  final Color curveColor;
  final Color anchorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final baselineY = size.height * 0.72;
    final baselinePaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.08, baselineY),
      Offset(size.width * 0.92, baselineY),
      baselinePaint,
    );

    final path = Path()
      ..moveTo(size.width * 0.1, size.height * 0.62)
      ..cubicTo(
        size.width * 0.3,
        size.height * 0.25,
        size.width * 0.52,
        size.height * 0.68,
        size.width * 0.82,
        size.height * 0.34,
      );

    final curvePaint = Paint()
      ..color = curveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, curvePaint);

    final anchor = Offset(size.width * 0.82, size.height * 0.34);
    canvas.drawCircle(
      anchor,
      7.0,
      Paint()..color = anchorColor.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      anchor,
      3.5,
      Paint()..color = anchorColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SiqueTrendWavePainter oldDelegate) =>
      oldDelegate.baselineColor != baselineColor ||
      oldDelegate.curveColor != curveColor ||
      oldDelegate.anchorColor != anchorColor;
}

/// Refined concentric metabolic rings with subtle ambient glow for WelcomeScreen.
class SiqueMetabolicOrbIllustration extends StatelessWidget {
  const SiqueMetabolicOrbIllustration({
    super.key,
    this.size = 112,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SiqueMetabolicOrbPainter(
          outerRingColor: sc.cardBorder,
          midRingColor: sc.textMuted.withValues(alpha: 0.45),
          innerRingColor: sc.activeBlue,
          glowColor: sc.activeBlue.withValues(alpha: 0.16),
          coreColor: sc.textPrimary,
        ),
      ),
    );
  }
}

class _SiqueMetabolicOrbPainter extends CustomPainter {
  const _SiqueMetabolicOrbPainter({
    required this.outerRingColor,
    required this.midRingColor,
    required this.innerRingColor,
    required this.glowColor,
    required this.coreColor,
  });

  final Color outerRingColor;
  final Color midRingColor;
  final Color innerRingColor;
  final Color glowColor;
  final Color coreColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide * 0.44;

    // Ambient radial glow.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [glowColor, glowColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromCircle(center: center, radius: maxR * 1.1));
    canvas.drawCircle(center, maxR * 1.1, glowPaint);

    // Outer ring.
    canvas.drawCircle(
      center,
      maxR,
      Paint()
        ..color = outerRingColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Middle dashed-feel arc.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxR * 0.72),
      -math.pi * 0.35,
      math.pi * 1.5,
      false,
      Paint()
        ..color = midRingColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Inner active ring.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxR * 0.44),
      math.pi * 0.15,
      math.pi * 1.45,
      false,
      Paint()
        ..color = innerRingColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Center core dot.
    canvas.drawCircle(
      center,
      4.0,
      Paint()..color = coreColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SiqueMetabolicOrbPainter oldDelegate) =>
      oldDelegate.outerRingColor != outerRingColor ||
      oldDelegate.midRingColor != midRingColor ||
      oldDelegate.innerRingColor != innerRingColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.coreColor != coreColor;
}

/// Minimal geometric completion emblem for WeeklyChallengeCard & CheckinReviewSheet.
class SiqueTrophyRingIllustration extends StatelessWidget {
  const SiqueTrophyRingIllustration({
    super.key,
    this.size = 44,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SiqueTrophyRingPainter(
          ringColor: sc.success,
          glowColor: sc.success.withValues(alpha: 0.16),
          checkColor: sc.success,
        ),
      ),
    );
  }
}

class _SiqueTrophyRingPainter extends CustomPainter {
  const _SiqueTrophyRingPainter({
    required this.ringColor,
    required this.glowColor,
    required this.checkColor,
  });

  final Color ringColor;
  final Color glowColor;
  final Color checkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.38;

    canvas.drawCircle(
      center,
      radius * 1.22,
      Paint()..color = glowColor,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75,
    );

    final checkPath = Path()
      ..moveTo(center.dx - radius * 0.36, center.dy + radius * 0.02)
      ..lineTo(center.dx - radius * 0.08, center.dy + radius * 0.30)
      ..lineTo(center.dx + radius * 0.38, center.dy - radius * 0.24);

    canvas.drawPath(
      checkPath,
      Paint()
        ..color = checkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SiqueTrophyRingPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.checkColor != checkColor;
}
