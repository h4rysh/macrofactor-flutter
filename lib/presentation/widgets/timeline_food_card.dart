import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:flutter/semantics.dart';
import '../../domain/models/food_models.dart';
import '../theme/app_theme.dart';
import 'food_svg_icon.dart';
import 'sique_origin_menu.dart';

/// Food card inside the Sique timeline slot with magnetic swipe physics.
class TimelineFoodCard extends StatefulWidget {
  const TimelineFoodCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onDelete,
    this.onDuplicate,
    this.isGrouped = false,
    this.isFreshArrival = false,
    this.onArrivalHighlightComplete,
  });

  final DailyFoodLogEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onDuplicate;

  /// When true, renders as a flush row inside a parent grouped meal card
  /// (no outer card border, margin, or drop shadow — separated by dividers).
  final bool isGrouped;

  /// When true, plays a one-shot 380ms scale settle and accent sheen sweep
  /// on mount (skipped when animations are disabled).
  final bool isFreshArrival;

  /// Called once when the arrival highlight animation completes.
  final VoidCallback? onArrivalHighlightComplete;

  @override
  State<TimelineFoodCard> createState() => _TimelineFoodCardState();
}

class _TimelineFoodCardState extends State<TimelineFoodCard>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<_SwipeFeedbackState> _swipeState =
      ValueNotifier(const _SwipeFeedbackState(progress: 0.0, reached: false));
  late final AnimationController _arrivalController;
  late final CurvedAnimation _arrivalProgress;
  bool _arrivalStarted = false;

  @override
  void initState() {
    super.initState();
    _arrivalController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _arrivalProgress = CurvedAnimation(
      parent: _arrivalController,
      curve: AppMotion.easeOut,
    );
    _arrivalController.addStatusListener(_handleArrivalStatus);
  }

  void _handleArrivalStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onArrivalHighlightComplete?.call();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startArrivalIfNeeded();
  }

  @override
  void didUpdateWidget(covariant TimelineFoodCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isFreshArrival) {
      if (_arrivalStarted || _arrivalController.value != 0.0) {
        _arrivalStarted = false;
        _arrivalController.reset();
      }
      return;
    }
    _startArrivalIfNeeded();
  }

  void _startArrivalIfNeeded() {
    if (!_arrivalStarted &&
        widget.isFreshArrival &&
        !MediaQuery.disableAnimationsOf(context)) {
      _arrivalStarted = true;
      _arrivalController.forward();
    }
  }

  @override
  void dispose() {
    _arrivalController.removeStatusListener(_handleArrivalStatus);
    _arrivalProgress.dispose();
    _arrivalController.dispose();
    _swipeState.dispose();
    super.dispose();
  }

  Widget _buildSwipeBackground({
    required BuildContext context,
    required bool isDuplicate,
    required Color baseColor,
    required IconData icon,
    required String label,
    required bool disableAnimations,
    required bool isGrouped,
  }) {
    return ValueListenableBuilder<_SwipeFeedbackState>(
      valueListenable: _swipeState,
      builder: (context, state, _) {
        final p = state.progress.clamp(0.0, 1.0);
        final alpha = disableAnimations ? 0.16 : (0.10 + 0.14 * p);
        final dragScale = disableAnimations ? 1.0 : (0.78 + 0.34 * p);
        final reachedPop =
            disableAnimations ? 1.0 : (state.reached ? 1.14 : 1.0);
        final iconWidget = Transform.scale(
          scale: dragScale,
          child: AnimatedScale(
            scale: reachedPop,
            duration: disableAnimations ? Duration.zero : AppMotion.micro,
            curve: AppMotion.stitchSpring,
            child: Icon(icon, color: baseColor, size: 20),
          ),
        );
        return Container(
          margin:
              isGrouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 8),
          alignment: isDuplicate ? Alignment.centerLeft : Alignment.centerRight,
          padding: EdgeInsets.only(
            left: isDuplicate ? 20 : 0,
            right: isDuplicate ? 0 : 20,
          ),
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: alpha),
            borderRadius:
                isGrouped ? BorderRadius.zero : AppRadii.lgBorderRadius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isDuplicate) ...[
                iconWidget,
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: baseColor,
                  ),
                ),
              ] else ...[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: baseColor,
                  ),
                ),
                const SizedBox(width: 8),
                iconWidget,
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final onTap = widget.onTap;
    final onDelete = widget.onDelete;
    final onDuplicate = widget.onDuplicate;
    final isGrouped = widget.isGrouped;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final period = entry.loggedAt.hour < 12 ? 'AM' : 'PM';
    final timeStr =
        '${entry.loggedAt.hour % 12 == 0 ? 12 : entry.loggedAt.hour % 12}:${entry.loggedAt.minute.toString().padLeft(2, '0')} $period';

    final cardContent = Container(
      margin: isGrouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 8),
      padding: isGrouped
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
          : const EdgeInsets.all(12),
      decoration: isGrouped
          ? const BoxDecoration(color: Colors.transparent)
          : BoxDecoration(
              color: context.sc.cardSurface,
              borderRadius: AppRadii.lgBorderRadius,
              border: Border.all(color: context.sc.cardBorder, width: 1),
              boxShadow: [
                BoxShadow(
                  color: context.sc.cardShadow,
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
      child: Row(
        children: [
          // Food Icon (concentric inner rounding inside card padding)
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.sc.cardElevated.withValues(alpha: 0.7),
              borderRadius: AppRadii.concentricBorderRadius(
                isGrouped ? AppRadii.xl : AppRadii.lg,
                isGrouped
                    ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                    : const EdgeInsets.all(12),
                min: 8.0,
              ),
            ),
            child: FoodSvgIcon(iconName: entry.food.iconName, size: 24),
          ),
          const SizedBox(width: 12),

          // Title, timestamp & macro subtitle
          Expanded(
            child: AnimatedSize(
              duration: disableAnimations ? Duration.zero : AppMotion.fast,
              curve: AppMotion.easeOut,
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        timeStr,
                        style: AppTypography.numericCaption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.sc.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.food.name,
                          style: AppTypography.titleSmall.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Builder(
                    builder: (_) {
                      final rawUnit = entry.portionUnit.unitName.trim();
                      final cleanedUnit = rawUnit.startsWith('1 ')
                          ? rawUnit.substring(2).trim()
                          : rawUnit;
                      final isWhole =
                          entry.quantity == entry.quantity.roundToDouble();
                      final qtyStr = isWhole
                          ? entry.quantity.round().toString()
                          : entry.quantity.toStringAsFixed(1);
                      final servingText = '$qtyStr $cleanedUnit';
                      return Semantics(
                        label:
                            '${entry.effectiveCalories.round()} calories, ${entry.effectiveProtein.toStringAsFixed(1)} grams protein, ${entry.effectiveCarbs.toStringAsFixed(1)} grams carbs, ${entry.effectiveFat.toStringAsFixed(1)} grams fat, $servingText',
                        child: Text(
                          '${entry.effectiveCalories.round()} kcal • ${entry.effectiveProtein.toStringAsFixed(1)}P • ${entry.effectiveCarbs.toStringAsFixed(1)}C • ${entry.effectiveFat.toStringAsFixed(1)}F • $servingText',
                          style: AppTypography.numericCaption.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: context.sc.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Trailing ••• origin-aware menu
          SiqueOriginMenuButton<String>(
            tooltip: 'Food options',
            icon: Icon(
              Icons.more_horiz_rounded,
              color: context.sc.textSecondary,
              size: 20,
            ),
            onSelected: (value) {
              if (value == 'edit') {
                onTap();
              } else if (value == 'duplicate') {
                onDuplicate?.call();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            items: [
              const SiqueOriginMenuItem<String>(
                value: 'edit',
                label: 'Edit',
                icon: Icons.edit_outlined,
              ),
              if (onDuplicate != null)
                const SiqueOriginMenuItem<String>(
                  value: 'duplicate',
                  label: 'Duplicate',
                  icon: Icons.copy_rounded,
                ),
              const SiqueOriginMenuItem<String>(
                value: 'delete',
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                isDestructive: true,
              ),
            ],
          ),
        ],
      ),
    );

    final Widget interactiveCard = (widget.isFreshArrival && !disableAnimations)
        ? AnimatedBuilder(
            animation: _arrivalProgress,
            child: cardContent,
            builder: (context, child) {
              final t = _arrivalProgress.value;
              final scale = 0.985 + 0.015 * t;
              final sheenAlpha = (1.0 - t) * 0.28;
              final borderRadius =
                  isGrouped ? BorderRadius.zero : AppRadii.lgBorderRadius;
              return Transform.scale(
                scale: scale,
                child: Stack(
                  children: [
                    child!,
                    if (sheenAlpha > 0.001)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Padding(
                            padding: isGrouped
                                ? EdgeInsets.zero
                                : const EdgeInsets.only(bottom: 8),
                            child: ClipRRect(
                              borderRadius: borderRadius,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment(-2.0 + 3.0 * t, 0.0),
                                    end: Alignment(-1.0 + 3.0 * t, 0.0),
                                    colors: [
                                      context.sc.accent.withValues(alpha: 0.0),
                                      context.sc.accent
                                          .withValues(alpha: sheenAlpha),
                                      context.sc.accent.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          )
        : cardContent;

    return Dismissible(
      key: ValueKey(
        entry.id ?? '${entry.foodId}_${entry.loggedAt.microsecondsSinceEpoch}',
      ),
      direction: onDuplicate != null
          ? DismissDirection.horizontal
          : DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onDuplicate?.call();
          return false;
        }
        return true;
      },
      onDismissed: (_) {
        AppSounds.deleteUndo();
        onDelete();
      },
      onUpdate: (details) {
        if (details.reached && !details.previousReached) {
          AppHaptics.thresholdSnap();
          AppSounds.detent(rate: 1.15);
        } else if (!details.reached && details.previousReached) {
          AppHaptics.detent();
          AppSounds.detent(rate: 0.90);
        }
        _swipeState.value = _SwipeFeedbackState(
          progress: details.progress,
          reached: details.reached,
        );
      },
      background: _buildSwipeBackground(
        context: context,
        isDuplicate: true,
        baseColor: context.sc.activeBlueText,
        icon: Icons.copy_rounded,
        label: 'Duplicate',
        disableAnimations: disableAnimations,
        isGrouped: isGrouped,
      ),
      secondaryBackground: _buildSwipeBackground(
        context: context,
        isDuplicate: false,
        baseColor: context.sc.errorText,
        icon: Icons.delete_outline_rounded,
        label: 'Delete',
        disableAnimations: disableAnimations,
        isGrouped: isGrouped,
      ),
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Delete food item'): onDelete,
          if (onDuplicate != null)
            const CustomSemanticsAction(label: 'Duplicate food item'):
                onDuplicate,
        },
        child: SiqueBouncy(
          scaleDown: isGrouped ? 0.992 : 0.985,
          enableHaptics: false,
          onTap: onTap,
          child: interactiveCard,
        ),
      ),
    );
  }
}

@immutable
class _SwipeFeedbackState {
  const _SwipeFeedbackState({
    required this.progress,
    required this.reached,
  });

  final double progress;
  final bool reached;
}
