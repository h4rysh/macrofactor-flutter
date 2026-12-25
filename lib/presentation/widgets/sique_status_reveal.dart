import 'package:flutter/material.dart';

/// Subtle left-to-right settle reveal strictly for brief transient status text
/// (e.g. "Syncing..." -> "Synced", calibration confirmations).
///
/// Never use this widget on primary calorie, macro, or weight numbers, food
/// rows, or numeric inputs.
class SiqueStatusReveal extends StatefulWidget {
  const SiqueStatusReveal({
    super.key,
    required this.text,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
    this.duration = const Duration(milliseconds: 220),
    this.animateOnMount = false,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final TextAlign? textAlign;
  final Duration duration;
  final bool animateOnMount;

  @override
  State<SiqueStatusReveal> createState() => _SiqueStatusRevealState();
}

class _SiqueStatusRevealState extends State<SiqueStatusReveal>
    with SingleTickerProviderStateMixin {
  static const String _glyphs = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.animateOnMount ? 0.0 : 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (widget.animateOnMount && _controller.value == 0.0) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant SiqueStatusReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.text != widget.text) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatText(double progress) {
    final target = widget.text;
    if (progress >= 1.0 || target.isEmpty) return target;
    final settledCount = (target.length * progress).floor();
    final step = (progress * 10).floor();
    final buffer = StringBuffer();
    for (var i = 0; i < target.length; i++) {
      final ch = target[i];
      if (i < settledCount ||
          ch == ' ' ||
          ch == '•' ||
          ch == '.' ||
          ch == ',') {
        buffer.write(ch);
      } else {
        final code = ch.codeUnitAt(0);
        final isLetter =
            (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
        if (!isLetter) {
          buffer.write(ch);
        } else {
          final replacement = _glyphs[(code + i + step) % _glyphs.length];
          buffer.write(
            code >= 97 ? replacement.toLowerCase() : replacement,
          );
        }
      }
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return Semantics(
        label: widget.text,
        excludeSemantics: true,
        child: Text(
          widget.text,
          style: widget.style,
          maxLines: widget.maxLines,
          overflow: widget.overflow,
          textAlign: widget.textAlign,
        ),
      );
    }

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Text(
            _formatText(_controller.value),
            style: widget.style,
            maxLines: widget.maxLines,
            overflow: widget.overflow,
            textAlign: widget.textAlign,
          );
        },
      ),
    );
  }
}
