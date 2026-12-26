import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// A single option inside [SiqueSlidingSegment].
@immutable
class SiqueSegmentOption<T> {
  const SiqueSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Bespoke Matte Obsidian physics-spring sliding capsule segmented control.
///
/// Supports both tap selection and horizontal drag scrubbing across options,
/// firing [AppHaptics.detent] on each segment boundary crossed. Honors
/// [MediaQuery.disableAnimationsOf] by snapping instantly.
class SiqueSlidingSegment<T> extends StatefulWidget {
  const SiqueSlidingSegment({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 54.0,
    this.compact = false,
    this.enableSound = true,
  }) : assert(options.length >= 2, 'SiqueSlidingSegment needs >= 2 options');

  final List<SiqueSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final bool compact;
  final bool enableSound;

  @override
  State<SiqueSlidingSegment<T>> createState() => _SiqueSlidingSegmentState<T>();
}

class _SiqueSlidingSegmentState<T> extends State<SiqueSlidingSegment<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isDragging = false;
  int? _dragPreviewIndex;

  int get _selectedIndex {
    final idx = widget.options.indexWhere((o) => o.value == widget.selected);
    return idx >= 0 ? idx : 0;
  }

  double get _maxIndex => (widget.options.length - 1).toDouble();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: _selectedIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant SiqueSlidingSegment<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging &&
        (oldWidget.selected != widget.selected ||
            oldWidget.options.length != widget.options.length)) {
      _animateTo(_selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target.clamp(0.0, _maxIndex);
      return;
    }
    final sim = SpringSimulation(
      AppMotion.fluidSpring,
      _controller.value,
      target.clamp(0.0, _maxIndex),
      0.0,
      tolerance: AppMotion.springTolerance,
    );
    _controller.animateWith(sim);
  }

  void _selectIndex(int index, {bool playSound = true}) {
    final safeIdx = index.clamp(0, widget.options.length - 1);
    final nextValue = widget.options[safeIdx].value;
    if (nextValue != widget.selected) {
      AppHaptics.selectionClick();
      widget.onChanged(nextValue);
    }
    _animateTo(safeIdx.toDouble());
  }

  void _handleDragUpdate(DragUpdateDetails details, double trackWidth) {
    final count = widget.options.length;
    final segmentWidth = trackWidth / count;
    if (segmentWidth <= 0) return;

    final rawIndex = ((details.localPosition.dx / segmentWidth) - 0.5).clamp(
      0.0,
      _maxIndex,
    );
    _controller.value = rawIndex;
    final nearest = rawIndex.round().clamp(0, count - 1);
    if (_dragPreviewIndex != nearest) {
      setState(() => _dragPreviewIndex = nearest);
      AppHaptics.detent();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    final hadDragPreview = _dragPreviewIndex != null;
    final targetIdx = (_dragPreviewIndex ?? _controller.value.round()).clamp(
      0,
      widget.options.length - 1,
    );
    setState(() {
      _isDragging = false;
      _dragPreviewIndex = null;
    });
    _selectIndex(targetIdx, playSound: !hadDragPreview);
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final count = widget.options.length;
    const pad = 3.0;

    final effectiveHeight = widget.height < 54.0 ? 54.0 : widget.height;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Center(
        child: Container(
          height: effectiveHeight,
          padding: const EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: sc.cardElevated,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: sc.cardBorder, width: 0.8),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : (widget.compact ? count * 56.0 : count * 92.0);
              final thumbWidth = trackWidth / count;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) {
                  setState(() {
                    _isDragging = true;
                    _dragPreviewIndex = _selectedIndex;
                  });
                },
                onHorizontalDragUpdate: (d) => _handleDragUpdate(d, trackWidth),
                onHorizontalDragEnd: _handleDragEnd,
                onHorizontalDragCancel: () {
                  setState(() {
                    _isDragging = false;
                    _dragPreviewIndex = null;
                  });
                  _animateTo(_selectedIndex.toDouble());
                },
                child: SizedBox(
                  width: trackWidth,
                  height: effectiveHeight - pad * 2,
                  child: Stack(
                    children: [
                      RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) {
                            final dx =
                                _controller.value.clamp(
                                  -0.08,
                                  _maxIndex + 0.08,
                                ) *
                                thumbWidth;
                            return Transform.translate(
                              offset: Offset(dx, 0),
                              child: Container(
                                width: thumbWidth,
                                height: double.infinity,
                                decoration: BoxDecoration(
                                  color: sc.buttonBackground,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < count; i++)
                            Expanded(
                              child: _SegmentLabel<T>(
                                option: widget.options[i],
                                isSelected:
                                    (_dragPreviewIndex ?? _selectedIndex) == i,
                                compact: widget.compact,
                                onTap: () => _selectIndex(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SegmentLabel<T> extends StatelessWidget {
  const _SegmentLabel({
    required this.option,
    required this.isSelected,
    required this.compact,
    required this.onTap,
  });

  final SiqueSegmentOption<T> option;
  final bool isSelected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final fg = isSelected ? sc.buttonText : sc.textSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: option.label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: disableAnimations ? Duration.zero : AppMotion.micro,
                  curve: AppMotion.easeOut,
                  style: AppTypography.labelMedium.copyWith(
                    fontSize: compact ? 12 : 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (option.icon != null) ...[
                        Icon(option.icon, size: 14, color: fg),
                        const SizedBox(width: 4),
                      ],
                      Text(option.label, maxLines: 1, softWrap: false),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
