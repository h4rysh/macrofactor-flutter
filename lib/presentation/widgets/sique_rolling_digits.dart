import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';

/// Precision mechanical rolling digit odometer.
///
/// Renders a single plain [Text] when settled so `find.text(...)` widget tests
/// pass and idle layout cost is zero. When [text] changes (or on cooldown-gated
/// tab re-entry when [replayOnVisit] is true), changed numeric digits roll
/// vertically inside clipped slots with an 18ms right-to-left stagger.
class SiqueRollingDigits extends StatefulWidget {
  const SiqueRollingDigits({
    super.key,
    required this.text,
    required this.numericValue,
    this.style,
    this.duration = AppMotion.digitRoll,
    this.replayOnVisit = false,
  });

  final String text;
  final double numericValue;
  final TextStyle? style;
  final Duration duration;
  final bool replayOnVisit;

  @override
  State<SiqueRollingDigits> createState() => _SiqueRollingDigitsState();
}

class _SiqueRollingDigitsState extends State<SiqueRollingDigits>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late String _previousText;
  late double _previousValue;
  int _direction = 1;
  bool _wasTickerEnabled = false;
  Stopwatch? _replayCooldown;

  @override
  void initState() {
    super.initState();
    _previousText = widget.text;
    _previousValue = widget.numericValue;
    _controller =
        AnimationController(vsync: this, duration: widget.duration, value: 1.0)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() {
                _previousText = widget.text;
                _previousValue = widget.numericValue;
              });
            }
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      _previousText = widget.text;
      _previousValue = widget.numericValue;
      _wasTickerEnabled = true;
      return;
    }
    if (!widget.replayOnVisit) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final becameVisible = tickerEnabled && !_wasTickerEnabled;
    _wasTickerEnabled = tickerEnabled;
    if (becameVisible) {
      final watch = _replayCooldown;
      if (watch != null && watch.elapsed >= AppMotion.replayCooldown) {
        _replayCooldown = Stopwatch()..start();
        _previousText = _nudgeDigits(widget.text);
        _direction = 1;
        _controller.forward(from: 0.0);
      } else {
        _replayCooldown ??= Stopwatch()..start();
      }
    }
  }

  String _nudgeDigits(String source) {
    final buffer = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        final d = code - 48;
        buffer.write(((d + 9) % 10).toString());
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  @override
  void didUpdateWidget(covariant SiqueRollingDigits oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.text != widget.text) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _previousText = widget.text;
        _previousValue = widget.numericValue;
        _controller.value = 1.0;
        return;
      }
      _previousText = oldWidget.text;
      _previousValue = oldWidget.numericValue;
      _direction = widget.numericValue >= _previousValue ? 1 : -1;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isDigit(String ch) {
    if (ch.length != 1) return false;
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  ({String prefix, String core, String suffix}) _splitAffixes(String s) {
    var firstDigit = -1;
    var lastDigit = -1;
    for (var i = 0; i < s.length; i++) {
      if (_isDigit(s[i])) {
        if (firstDigit == -1) firstDigit = i;
        lastDigit = i;
      }
    }
    if (firstDigit == -1) {
      return (prefix: '', core: s, suffix: '');
    }
    return (
      prefix: s.substring(0, firstDigit),
      core: s.substring(firstDigit, lastDigit + 1),
      suffix: s.substring(lastDigit + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = AppTypography.withTabularFigures(
      widget.style ?? DefaultTextStyle.of(context).style,
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || !_controller.isAnimating) {
      return Text(widget.text, style: effectiveStyle);
    }

    final curr = widget.text;
    final prev = _previousText;
    final currParts = _splitAffixes(curr);
    final prevParts = _splitAffixes(prev);
    final fontSize = effectiveStyle.fontSize ?? 16.0;
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(fontSize);
    final lineHeight = scaledFontSize * (effectiveStyle.height ?? 1.18);
    final maxLen = currParts.core.length > prevParts.core.length
        ? currParts.core.length
        : prevParts.core.length;
    final prevPad = prevParts.core.padLeft(maxLen, ' ');
    final currPad = currParts.core.padLeft(maxLen, ' ');

    // Identify digit slots right-to-left for an 18ms stagger wave.
    var digitOrderFromRight = 0;
    final staggerByIndex = List<double>.filled(maxLen, 0.0);
    for (var i = maxLen - 1; i >= 0; i--) {
      if (_isDigit(currPad[i]) && currPad[i] != prevPad[i]) {
        staggerByIndex[i] = (digitOrderFromRight * 18.0).clamp(0.0, 120.0);
        digitOrderFromRight++;
      }
    }

    final totalMs = widget.duration.inMilliseconds.toDouble().clamp(
      1.0,
      2000.0,
    );

    return Semantics(
      label: curr,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (currParts.prefix.isNotEmpty)
                  Text(currParts.prefix, style: effectiveStyle),
                for (var i = 0; i < maxLen; i++)
                  _buildSlot(
                    oldChar: prevPad[i],
                    newChar: currPad[i],
                    style: effectiveStyle,
                    lineHeight: lineHeight,
                    delayMs: staggerByIndex[i],
                    totalMs: totalMs,
                  ),
                if (currParts.suffix.isNotEmpty)
                  Text(currParts.suffix, style: effectiveStyle),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSlot({
    required String oldChar,
    required String newChar,
    required TextStyle style,
    required double lineHeight,
    required double delayMs,
    required double totalMs,
  }) {
    if (oldChar == newChar || !_isDigit(newChar)) {
      if (newChar == ' ' && oldChar != ' ') {
        return const SizedBox.shrink();
      }
      return Text(newChar, style: style);
    }

    final start = (delayMs / totalMs).clamp(0.0, 0.55);
    final raw = ((_controller.value - start) / (1.0 - start)).clamp(0.0, 1.0);
    final t = AppMotion.fluidPill.transform(raw).clamp(0.0, 1.15);
    final dir = _direction.toDouble();

    return ClipRect(
      child: SizedBox(
        height: lineHeight,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: Offset(0, -dir * lineHeight * t),
              child: Opacity(
                opacity: (1.0 - raw * 1.15).clamp(0.0, 1.0),
                child: Text(oldChar, style: style),
              ),
            ),
            Transform.translate(
              offset: Offset(0, dir * lineHeight * (1.0 - t)),
              child: Opacity(
                opacity: (raw * 1.3).clamp(0.0, 1.0),
                child: Text(newChar, style: style),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
