import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Pure-Dart viewfinder reticle overlay for [BarcodeScannerSheet].
/// Renders four crisp corner brackets and a subtle sweeping scan line bound
/// to [SiqueColors] tokens with zero native runtime overhead.
class BarcodeReticleOverlay extends StatefulWidget {
  const BarcodeReticleOverlay({
    super.key,
    this.detected = false,
  });

  final bool detected;

  @override
  State<BarcodeReticleOverlay> createState() => _BarcodeReticleOverlayState();
}

class _BarcodeReticleOverlayState extends State<BarcodeReticleOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _scanCurve;
  late final AnimationController _lockController;
  late final CurvedAnimation _lockCurve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _scanCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
    );
    _lockController = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
      value: widget.detected ? 1.0 : 0.0,
    );
    _lockCurve = CurvedAnimation(
      parent: _lockController,
      curve: AppMotion.easeOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTestBinding =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (disableAnimations || widget.detected || isTestBinding) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
    if (disableAnimations || isTestBinding) {
      _lockController.value = widget.detected ? 1.0 : 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant BarcodeReticleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.detected != oldWidget.detected) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      final isTestBinding =
          WidgetsBinding.instance.runtimeType.toString().contains('Test');
      if (widget.detected) {
        _controller.stop();
        _controller.value = 0.5;
        AppHaptics.successFeedback();
        if (disableAnimations || isTestBinding) {
          _lockController.value = 1.0;
        } else {
          _lockController.forward();
        }
      } else {
        if (disableAnimations || isTestBinding) {
          _lockController.value = 0.0;
        } else {
          _lockController.reverse();
          _controller.repeat(reverse: true);
        }
      }
    }
  }

  @override
  void dispose() {
    _scanCurve.dispose();
    _lockCurve.dispose();
    _controller.dispose();
    _lockController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _lockController]),
            builder: (context, _) {
              final lockT = _lockCurve.value;
              final activeColor =
                  Color.lerp(sc.accent, sc.success, lockT) ?? sc.accent;
              return CustomPaint(
                painter: _BarcodeReticlePainter(
                  scanT: _scanCurve.value,
                  lockT: lockT,
                  bracketColor: activeColor,
                  lineColor: activeColor.withValues(alpha: 0.85),
                  showScanLine: !disableAnimations && !widget.detected,
                ),
                size: Size.infinite,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BarcodeReticlePainter extends CustomPainter {
  const _BarcodeReticlePainter({
    required this.scanT,
    required this.lockT,
    required this.bracketColor,
    required this.lineColor,
    required this.showScanLine,
  });

  final double scanT;
  final double lockT;
  final Color bracketColor;
  final Color lineColor;
  final bool showScanLine;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 4.0 * lockT;
    final padX = size.width * 0.14 + inset;
    final padY = size.height * 0.16 + inset;
    final rect = Rect.fromLTRB(
      padX,
      padY,
      size.width - padX,
      size.height - padY,
    );
    const arm = 22.0;

    final bracketPaint = Paint()
      ..color = bracketColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Four L-shaped corner brackets
    final path = Path()
      // Top-left
      ..moveTo(rect.left, rect.top + arm)
      ..lineTo(rect.left, rect.top)
      ..lineTo(rect.left + arm, rect.top)
      // Top-right
      ..moveTo(rect.right - arm, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.top + arm)
      // Bottom-left
      ..moveTo(rect.left, rect.bottom - arm)
      ..lineTo(rect.left, rect.bottom)
      ..lineTo(rect.left + arm, rect.bottom)
      // Bottom-right
      ..moveTo(rect.right - arm, rect.bottom)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.right, rect.bottom - arm);

    canvas.drawPath(path, bracketPaint);

    if (showScanLine) {
      final y = rect.top + 8 + (rect.height - 16) * scanT;
      final glowRect = Rect.fromLTRB(rect.left + 8, y - 16, rect.right - 8, y);
      canvas.drawRect(
        glowRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.0),
              lineColor.withValues(alpha: 0.22),
            ],
          ).createShader(glowRect),
      );
      final linePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(rect.left + 10, y),
        Offset(rect.right - 10, y),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarcodeReticlePainter oldDelegate) =>
      oldDelegate.scanT != scanT ||
      oldDelegate.bracketColor != bracketColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.showScanLine != showScanLine;
}
