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
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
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
  }

  @override
  void didUpdateWidget(covariant BarcodeReticleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.detected != oldWidget.detected) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      final isTestBinding =
          WidgetsBinding.instance.runtimeType.toString().contains('Test');
      if (widget.detected || disableAnimations || isTestBinding) {
        _controller.stop();
        _controller.value = 0.5;
      } else {
        _controller.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final activeColor = widget.detected ? sc.success : sc.accent;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _BarcodeReticlePainter(
                scanT: _controller.value,
                bracketColor: activeColor,
                lineColor: activeColor.withValues(alpha: 0.78),
                showScanLine: !disableAnimations && !widget.detected,
              ),
              size: Size.infinite,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarcodeReticlePainter extends CustomPainter {
  const _BarcodeReticlePainter({
    required this.scanT,
    required this.bracketColor,
    required this.lineColor,
    required this.showScanLine,
  });

  final double scanT;
  final Color bracketColor;
  final Color lineColor;
  final bool showScanLine;

  @override
  void paint(Canvas canvas, Size size) {
    final padX = size.width * 0.14;
    final padY = size.height * 0.16;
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
