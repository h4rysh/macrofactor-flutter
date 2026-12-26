import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_feedback.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_sounds.dart';

/// Tactile spring-physics press wrapper for interactive Sique components.
///
/// Features:
/// - Visual press scale driven by [Listener] pointer-down/up/cancel so
///   `TapGestureRecognizer`'s `onTapCancel` (dispatched before `onLongPressStart`)
///   never pops the button back up mid-hold.
/// - Interruptible [SpringSimulation] (`AppMotion.tactilePress`) with bounded
///   [AnimationController] (`0.85..1.05`) and tight tolerance for `pumpAndSettle()`.
/// - Subtle `0.98` default scale for cards/tiles; pass `0.94` on compact
///   buttons/chips and `0.92` on the center FAB.
/// - Single-owner haptic intent via [haptic] (or legacy [enableHaptics]).
/// - Keyboard accessibility via [FocusableActionDetector] with focus highlight ring.
/// - Instant animation bypass when [MediaQuery.disableAnimationsOf] is true.
class SiqueBouncy extends StatefulWidget {
  const SiqueBouncy({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onLongPressStart,
    this.onLongPressEnd,
    this.onLongPressCancel,
    this.scaleDown = 0.98,
    this.behavior = HitTestBehavior.opaque,
    this.enableHaptics = true,
    this.haptic,
    this.sound = SiqueSound.none,
    this.hapticOnPressDown = false,
    this.enabled = true,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.focusBorderRadius,
    this.focusBorderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressEndCallback? onLongPressEnd;
  final VoidCallback? onLongPressCancel;
  final double scaleDown;
  final HitTestBehavior behavior;
  final bool enableHaptics;
  final SiqueHaptic? haptic;
  final SiqueSound sound;
  final bool hapticOnPressDown;
  final bool enabled;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;
  final BorderRadius? focusBorderRadius;
  final Color? focusBorderColor;

  @override
  State<SiqueBouncy> createState() => _SiqueBouncyState();
}

class _SiqueBouncyState extends State<SiqueBouncy>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isFocused = false;
  bool _disableAnimations = false;
  bool _isLongPressActive = false;
  Offset? _downPosition;
  bool _cancelledByDrag = false;
  bool _firedPressDownHaptic = false;

  bool get _isInteractive =>
      widget.enabled &&
      (widget.onTap != null ||
          widget.onLongPress != null ||
          widget.onLongPressStart != null);

  SiqueHaptic get _resolvedHaptic =>
      widget.haptic ??
      (widget.enableHaptics ? SiqueHaptic.light : SiqueHaptic.none);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.85,
      upperBound: 1.05,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (!mounted) return;
    final clamped = target.clamp(
      _controller.lowerBound,
      _controller.upperBound,
    );
    if (_disableAnimations) {
      _controller.value = 1.0;
      return;
    }
    final simulation = SpringSimulation(
      AppMotion.tactilePress,
      _controller.value,
      clamped,
      _controller.velocity,
      tolerance: AppMotion.springTolerance,
    );
    _controller.animateWith(simulation);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_isInteractive) return;
    _downPosition = event.position;
    _cancelledByDrag = false;
    _firedPressDownHaptic = false;
    if (widget.hapticOnPressDown && _resolvedHaptic != SiqueHaptic.none) {
      AppHaptics.trigger(_resolvedHaptic);
      _firedPressDownHaptic = true;
    }
    _animateTo(widget.scaleDown);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_isInteractive || _downPosition == null || _cancelledByDrag) return;
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _cancelledByDrag = true;
      _animateTo(1.0);
    }
  }

  void _handlePointerUpOrCancel(PointerEvent event) {
    if (!_isInteractive) return;
    _downPosition = null;
    if (event is PointerCancelEvent) {
      _firedPressDownHaptic = false;
      if (_isLongPressActive) {
        _isLongPressActive = false;
        widget.onLongPressCancel?.call();
      }
    }
    _animateTo(1.0);
  }

  void _invokeTap() {
    if (_cancelledByDrag) {
      _firedPressDownHaptic = false;
      return;
    }
    final alreadyFiredHaptic = _firedPressDownHaptic;
    _firedPressDownHaptic = false;
    if (alreadyFiredHaptic) {
      if (widget.sound != SiqueSound.none) {
        AppSounds.trigger(widget.sound);
      }
    } else if (_resolvedHaptic != SiqueHaptic.none &&
        widget.sound != SiqueSound.none) {
      AppFeedback.playPair(haptic: _resolvedHaptic, sound: widget.sound);
    } else if (_resolvedHaptic != SiqueHaptic.none) {
      AppHaptics.trigger(_resolvedHaptic);
    } else if (widget.sound != SiqueSound.none) {
      AppSounds.trigger(widget.sound);
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isInteractive = _isInteractive;

    return Semantics(
      button: isInteractive ? true : null,
      enabled: isInteractive ? true : null,
      label: widget.semanticLabel,
      onTap: isInteractive && widget.onTap != null ? _invokeTap : null,
      onLongPress: isInteractive && widget.onLongPress != null
          ? () {
              if (_resolvedHaptic != SiqueHaptic.none) {
                AppHaptics.mediumImpact();
              }
              widget.onLongPress!();
            }
          : null,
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
                ? Border.all(
                    color: widget.focusBorderColor ?? context.sc.activeBlue,
                    width: 2.0,
                  )
                : null,
          ),
          child: Listener(
            behavior: widget.behavior,
            onPointerDown: isInteractive ? _handlePointerDown : null,
            onPointerMove: isInteractive ? _handlePointerMove : null,
            onPointerUp: isInteractive ? _handlePointerUpOrCancel : null,
            onPointerCancel: isInteractive ? _handlePointerUpOrCancel : null,
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: widget.behavior,
              onTap: isInteractive && widget.onTap != null ? _invokeTap : null,
              onLongPress: isInteractive && widget.onLongPress != null
                  ? () {
                      if (_resolvedHaptic != SiqueHaptic.none) {
                        AppHaptics.mediumImpact();
                      }
                      widget.onLongPress!();
                    }
                  : null,
              onLongPressStart: isInteractive && widget.onLongPressStart != null
                  ? (details) {
                      _isLongPressActive = true;
                      widget.onLongPressStart!(details);
                    }
                  : null,
              onLongPressEnd: isInteractive
                  ? (details) {
                      _isLongPressActive = false;
                      widget.onLongPressEnd?.call(details);
                    }
                  : null,
              onLongPressCancel: isInteractive
                  ? () {
                      _isLongPressActive = false;
                      widget.onLongPressCancel?.call();
                    }
                  : null,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  child: widget.child,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _controller.value,
                      child: child,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
