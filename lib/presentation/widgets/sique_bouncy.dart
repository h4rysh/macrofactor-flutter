import 'dart:async';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';

/// Tactile spring-physics press wrapper for interactive Sique components.
///
/// Features:
/// - Immediate [onTap] invocation on TapUp (zero tap latency).
/// - Haptic feedback via [AppHaptics.lightImpact] on TapUp (never on cancelled taps).
/// - Clamped visual dwell using [clock.now] so quick taps produce visible scale feedback.
/// - Keyboard accessibility via [FocusableActionDetector] with focus highlight ring.
/// - Instant animation bypass when [MediaQuery.disableAnimationsOf] is true.
class SiqueBouncy extends StatefulWidget {
  const SiqueBouncy({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.982,
    this.duration,
    this.pressDownDuration = const Duration(milliseconds: 90),
    this.releaseDuration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOutCubic,
    this.behavior = HitTestBehavior.opaque,
    this.enableHaptics = true,
    this.enabled = true,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.focusBorderRadius,
    this.minDwell = AppMotion.tactileDwell,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final Duration? duration;
  final Duration pressDownDuration;
  final Duration releaseDuration;
  final Curve curve;
  final HitTestBehavior behavior;
  final bool enableHaptics;
  final bool enabled;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;
  final BorderRadius? focusBorderRadius;
  final Duration minDwell;

  @override
  State<SiqueBouncy> createState() => _SiqueBouncyState();
}

class _SiqueBouncyState extends State<SiqueBouncy> {
  bool _isPressed = false;
  bool _isFocused = false;
  DateTime? _pressStartTime;
  Timer? _dwellTimer;

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  @override
  void dispose() {
    _dwellTimer?.cancel();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) return;
    _dwellTimer?.cancel();
    _pressStartTime = clock.now();
    setState(() => _isPressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (!_isInteractive) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final startTime = _pressStartTime;

    _invokeTap();

    if (disableAnimations ||
        startTime == null ||
        widget.minDwell == Duration.zero) {
      if (_isPressed) {
        setState(() => _isPressed = false);
      }
      return;
    }

    final elapsed = clock.now().difference(startTime);
    final remaining = widget.minDwell - elapsed;

    if (remaining > Duration.zero) {
      _dwellTimer = Timer(remaining, () {
        if (mounted) {
          setState(() => _isPressed = false);
        }
      });
    } else {
      if (_isPressed) {
        setState(() => _isPressed = false);
      }
    }
  }

  void _handleTapCancel() {
    _dwellTimer?.cancel();
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _invokeTap() {
    if (widget.enableHaptics) {
      AppHaptics.lightImpact();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isInteractive = _isInteractive;
    final activeDuration = widget.duration ??
        (_isPressed ? widget.pressDownDuration : widget.releaseDuration);
    final effectiveDuration =
        disableAnimations ? Duration.zero : activeDuration;

    return Semantics(
      button: true,
      enabled: isInteractive,
      label: widget.semanticLabel,
      onTap: isInteractive && widget.onTap != null ? _invokeTap : null,
      child: FocusableActionDetector(
        enabled: isInteractive,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: (focused) {
          if (_isFocused != focused) {
            setState(() => _isFocused = focused);
          }
        },
        onFocusChange: (focused) {
          if (_isFocused != focused) {
            setState(() => _isFocused = focused);
          }
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (isInteractive && widget.onTap != null) {
                _invokeTap();
              }
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              if (isInteractive && widget.onTap != null) {
                _invokeTap();
              }
              return null;
            },
          ),
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: widget.focusBorderRadius ?? AppRadii.lgBorderRadius,
            border: _isFocused
                ? Border.all(color: context.sc.activeBlue, width: 2.0)
                : null,
          ),
          child: GestureDetector(
            behavior: widget.behavior,
            onTapDown: isInteractive ? _handleTapDown : null,
            onTapUp: isInteractive ? _handleTapUp : null,
            onTapCancel: isInteractive ? _handleTapCancel : null,
            onLongPress: isInteractive && widget.onLongPress != null
                ? () {
                    if (widget.enableHaptics) {
                      AppHaptics.mediumImpact();
                    }
                    widget.onLongPress!();
                  }
                : null,
            child: AnimatedScale(
              scale: _isPressed ? widget.scaleDown : 1.0,
              duration: effectiveDuration,
              curve: widget.curve,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
