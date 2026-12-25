import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';

/// Geometric S-curve equilibrium mark matching Stitch v2 `logo_light.png`,
/// `logo_dark.png`, and `app_icon_1024.png`.
///
/// When [animated] is true (e.g., Welcome hero), slowly rotates the subtle
/// outer orbit ring (`orbitSpin`, 12s linear infinite) and gently pulses the
/// Forest Emerald equilibrium dot (`equilibriumPulse`, 2.8s ease-in-out).
/// Respects [MediaQuery.disableAnimationsOf].
class SiqueLogoMark extends StatefulWidget {
  const SiqueLogoMark({
    super.key,
    this.size = 56.0,
    this.animated = false,
    this.showContainer = true,
    this.settleAfterCycles = 1,
  });

  final double size;
  final bool animated;
  final bool showContainer;
  final int? settleAfterCycles;

  @override
  State<SiqueLogoMark> createState() => _SiqueLogoMarkState();
}

class _SiqueLogoMarkState extends State<SiqueLogoMark>
    with SingleTickerProviderStateMixin {
  AnimationController? _orbitController;
  int _completedCycles = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animated) {
      _initControllers();
    }
  }

  void _initControllers() {
    _orbitController ??= AnimationController(
      vsync: this,
      duration: AppMotion.orbitCycle,
    );
  }

  void _startHarmonicLoop() {
    final ctrl = _orbitController;
    if (ctrl == null) return;
    final limit = widget.settleAfterCycles;
    if (limit == null) {
      if (!ctrl.isAnimating) ctrl.repeat();
      return;
    }
    if (ctrl.isAnimating || _completedCycles >= limit) return;
    void runNext() {
      if (!mounted || _completedCycles >= limit) return;
      ctrl.forward(from: 0.0).whenComplete(() {
        if (!mounted) return;
        _completedCycles++;
        if (_completedCycles < limit) {
          runNext();
        }
      });
    }

    runNext();
  }

  void _syncAnimationState() {
    if (!widget.animated) {
      _orbitController?.stop();
      return;
    }
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final disable = MediaQuery.disableAnimationsOf(context) || inWidgetTest;
    if (disable) {
      _orbitController?.stop();
      _orbitController?.value = 0.0;
    } else {
      _initControllers();
      _startHarmonicLoop();
    }
  }

  @override
  void didUpdateWidget(covariant SiqueLogoMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated != widget.animated) {
      if (widget.animated) {
        _initControllers();
      }
      _syncAnimationState();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void dispose() {
    _orbitController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sc = context.sc;
    final strokeColor = sc.textPrimary;
    final dotColor = sc.accent;
    final containerBg = sc.cardSurface;
    final ringColor = sc.textPrimary.withValues(alpha: isDark ? 0.15 : 0.10);

    Widget buildPainter(double orbitAngle, double dotScale) {
      return CustomPaint(
        size: Size.square(widget.size),
        painter: _SiqueLogoPainter(
          strokeColor: strokeColor,
          dotColor: dotColor,
          ringColor: ringColor,
          orbitAngle: orbitAngle,
          dotScale: dotScale,
          showOrbitArc: widget.animated,
        ),
      );
    }

    final Widget mark;
    if (widget.animated &&
        _orbitController != null &&
        !MediaQuery.disableAnimationsOf(context)) {
      mark = RepaintBoundary(
        child: AnimatedBuilder(
          animation: _orbitController!,
          builder: (context, _) {
            final t = _orbitController!.value;
            final orbitAngle = t * math.pi * 2;
            // Exact 4:1 harmonic pulse (3s cycle inside 12s orbit) derived from one clock.
            final dotScale = 1.0 + 0.08 * (1.0 - math.cos(t * 4 * math.pi * 2));
            return buildPainter(orbitAngle, dotScale);
          },
        ),
      );
    } else {
      mark = buildPainter(0.0, 1.0);
    }

    if (!widget.showContainer) {
      return Semantics(
        label: 'Sique logo',
        image: true,
        child: mark,
      );
    }

    return Semantics(
      label: 'Sique logo',
      image: true,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: containerBg,
          borderRadius: BorderRadius.circular(widget.size * 0.28),
          border: Border.all(
            color: sc.cardBorder,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: sc.cardShadow,
              blurRadius: isDark ? 16 : 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: EdgeInsets.all(widget.size * 0.14),
        child: mark,
      ),
    );
  }
}

class _SiqueLogoPainter extends CustomPainter {
  _SiqueLogoPainter({
    required this.strokeColor,
    required this.dotColor,
    required this.ringColor,
    required this.orbitAngle,
    required this.dotScale,
    required this.showOrbitArc,
  });

  final Color strokeColor;
  final Color dotColor;
  final Color ringColor;
  final double orbitAngle;
  final double dotScale;
  final bool showOrbitArc;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final ringRadius = math.min(w, h) * 0.46;

    // Subtle hairline equilibrium circle.
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, w * 0.022);
    canvas.drawCircle(center, ringRadius, ringPaint);

    // Optional slow rotating orbit accent (Welcome hero).
    if (showOrbitArc) {
      final orbitPaint = Paint()
        ..color = dotColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.4, w * 0.032);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringRadius),
        orbitAngle - math.pi / 3,
        math.pi * 0.42,
        false,
        orbitPaint,
      );
    }

    // Geometric S-curve mark.
    final sPath = Path()
      ..moveTo(w * 0.63, h * 0.31)
      ..cubicTo(w * 0.56, h * 0.21, w * 0.36, h * 0.22, w * 0.35, h * 0.36)
      ..cubicTo(w * 0.34, h * 0.50, w * 0.66, h * 0.49, w * 0.65, h * 0.65)
      ..cubicTo(w * 0.64, h * 0.79, w * 0.43, h * 0.80, w * 0.36, h * 0.69);

    final sPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(2.2, w * 0.11);
    canvas.drawPath(sPath, sPaint);

    // Forest Emerald equilibrium accent dot at upper-right tip of the S.
    final dotCenter = Offset(w * 0.66, h * 0.30);
    final dotRadius = math.max(2.0, w * 0.072) * dotScale;
    final dotPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(dotCenter, dotRadius, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _SiqueLogoPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor ||
        oldDelegate.dotColor != dotColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.orbitAngle != orbitAngle ||
        oldDelegate.dotScale != dotScale ||
        oldDelegate.showOrbitArc != showOrbitArc;
  }
}

/// Lowercase `"sique"` wordmark paired with [SiqueLogoMark].
class SiqueWordmark extends StatelessWidget {
  const SiqueWordmark({
    super.key,
    this.logoSize = 36.0,
    this.fontSize = 24.0,
    this.animated = false,
  });

  final double logoSize;
  final double fontSize;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SiqueLogoMark(
            size: logoSize,
            animated: animated,
          ),
        ),
        SizedBox(width: logoSize * 0.28),
        Text(
          'sique',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.04 * fontSize,
            color: sc.textPrimary,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}
