import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/local/app_database.dart';
import '../../domain/algorithms/whole_food_hint_service.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/models/weekly_challenge_model.dart';
import '../providers/app_providers.dart';
import '../providers/ui_query_providers.dart';
import '../theme/extensions/sique_colors.dart';
import '../theme/tokens/app_feedback.dart';
import '../theme/tokens/app_haptics.dart';
import '../theme/tokens/app_motion.dart';
import '../theme/tokens/app_radii.dart';
import '../theme/tokens/app_sounds.dart';
import '../theme/tokens/app_spacing.dart';
import '../theme/tokens/app_typography.dart';
import 'sique_bouncy.dart';
import 'sique_illustrations.dart';
import 'sique_sheet_grabber.dart';
import 'sique_tonal_card.dart';
import 'strategy/strategy_preferences_sheet.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Exact completed challenge count for the active user, recomputed when
/// the database, account epoch, or active challenge deck changes.
final completedChallengesCountProvider = Provider<int>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(weeklyChallengesProvider);
  final db = ref.watch(databaseProvider);
  return db.challengesDao.countCompletedChallenges(userId: db.currentUserId);
});

/// Interactive container displaying active weekly behavioral challenges
/// as an Apple Fitness 3-Ring Progress Strip.
class WeeklyChallengesSection extends ConsumerStatefulWidget {
  const WeeklyChallengesSection({super.key});

  @override
  ConsumerState<WeeklyChallengesSection> createState() =>
      _WeeklyChallengesSectionState();
}

class _WeeklyChallengesSectionState
    extends ConsumerState<WeeklyChallengesSection> {
  int _selectedIndex = 0;
  String? _prevDeckKey;
  bool? _prevAllCompleted;
  int _confettiSeed = 0;

  Color _ringColor(SiqueColors sc, WeeklyChallengeModel c) {
    if (c.isWildcard) return sc.textPrimary;
    switch (c.type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return sc.accent;
      case ChallengeType.fiberBuilder:
        return sc.accentStrong;

      default:
        return sc.textSecondary;
    }
  }

  IconData _ringIcon(WeeklyChallengeModel c) {
    if (c.isWildcard) return Icons.bolt_rounded;
    switch (c.type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return Icons.fitness_center_rounded;
      case ChallengeType.fiberBuilder:
        return Icons.grass_rounded;
      default:
        return Icons.emoji_events_rounded;
    }
  }

  void _openDetailSheet(
    BuildContext context,
    WeeklyChallengeModel initial,
    List<WeeklyChallengeModel> currentDeck,
  ) {
    final slotIsWildcard = initial.isWildcard;
    final initialId = initial.id;
    final sameSlotList = currentDeck
        .where((c) => c.isWildcard == slotIsWildcard)
        .toList();
    final initialOrdinal = sameSlotList.indexWhere((c) => c.id == initialId);
    final initialSlotCount = sameSlotList.length;

    showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) {
        return Consumer(
          builder: (sheetCtx, sheetRef, __) {
            final sc = sheetCtx.sc;
            final currentList = sheetRef.watch(weeklyChallengesProvider);
            WeeklyChallengeModel? live;
            for (final c in currentList) {
              if (c.id == initialId) {
                live = c;
                break;
              }
            }
            if (live == null) {
              final candidates = currentList
                  .where((c) => c.isWildcard == slotIsWildcard)
                  .toList();
              if (initialOrdinal >= 0 &&
                  candidates.length == initialSlotCount &&
                  initialOrdinal < candidates.length) {
                live = candidates[initialOrdinal];
              }
            }
            if (live == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (sheetCtx.mounted && Navigator.of(sheetCtx).canPop()) {
                  Navigator.of(sheetCtx).pop();
                }
              });
              return const SizedBox.shrink();
            }
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: sc.cardSurface,
                  border: Border(
                    top: BorderSide(color: sc.cardBorder, width: 1.0),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SiqueSheetGrabber(
                          margin: EdgeInsets.only(bottom: 12),
                        ),
                        WeeklyChallengeCard(
                          challenge: live,
                          embedded: true,
                          key: Key('weekly_challenge_${live.id}'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final challenges = ref.watch(weeklyChallengesProvider);

    if (challenges.isEmpty) {
      _prevDeckKey = null;
      _prevAllCompleted = null;
      return const SizedBox.shrink();
    }

    final visible = challenges.take(3).toList();
    final deckKey = visible.map((c) => c.id).join('|');
    final allCompleted =
        visible.length == 3 &&
        visible.every(
          (c) => c.targetValue > 0 && c.currentValue >= c.targetValue,
        );
    final isVisibleTab = TickerMode.valuesOf(context).enabled;
    if (isVisibleTab &&
        _prevDeckKey == deckKey &&
        _prevAllCompleted == false &&
        allCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppFeedback.playPair(
            haptic: SiqueHaptic.milestoneBloom,
            sound: SiqueSound.milestone,
          );
          setState(() => _confettiSeed++);
        }
      });
    }
    _prevDeckKey = deckKey;
    _prevAllCompleted = allCompleted;
    final safeIdx = _selectedIndex.clamp(0, visible.length - 1);
    final selected = visible[safeIdx];
    final totalDone = visible.fold<int>(
      0,
      (sum, c) => sum + c.currentValue.round(),
    );
    final totalTarget = visible.fold<int>(
      0,
      (sum, c) => sum + c.targetValue.round(),
    );
    final completedHistoryCount = ref.watch(completedChallengesCountProvider);
    final trophySemantics = completedHistoryCount == 1
        ? '1 past challenge completed'
        : '$completedHistoryCount past challenges completed';

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        SiqueTonalCard(
          borderRadius: AppRadii.cardLarge,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: "Weekly Challenges" left + Trophy count + aggregate progress right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Weekly Challenges',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: sc.textPrimary,
                            ),
                          ),
                        ),
                        if (completedHistoryCount > 0) ...[
                          const SizedBox(width: 8),
                          Semantics(
                            label: trophySemantics,
                            excludeSemantics: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: sc.cardElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: sc.cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.emoji_events_rounded,
                                    size: 12,
                                    color: sc.accent,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$completedHistoryCount',
                                    style: AppTypography.labelSmall.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: sc.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$totalDone / $totalTarget days',
                        maxLines: 1,
                        style: AppTypography.numericSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: sc.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // 3 Circular Progress Rings side-by-side
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int i = 0; i < visible.length; i++)
                    Expanded(
                      child: _ChallengeRingTile(
                        key: ValueKey('ring_${visible[i].id}'),
                        index: i,
                        challenge: visible[i],
                        color: _ringColor(sc, visible[i]),
                        icon: _ringIcon(visible[i]),
                        isSelected: i == safeIdx,
                        onTap: () {
                          AppHaptics.selectionClick();
                          setState(() => _selectedIndex = i);
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Tappable detail row directly below
              SiqueBouncy(
                semanticLabel:
                    '${selected.title}, ${selected.currentValue.round()} of ${selected.targetValue.round()} days, view food hints',
                onTap: () => _openDetailSheet(context, selected, visible),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : AppMotion.fast,
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  if (currentChild != null) currentChild,
                                ],
                              ),
                          transitionBuilder: (child, animation) {
                            final curved = CurvedAnimation(
                              parent: animation,
                              curve: AppMotion.easeOut,
                            );
                            return FadeTransition(
                              opacity: curved,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.04, 0.0),
                                  end: Offset.zero,
                                ).animate(curved),
                                child: child,
                              ),
                            );
                          },
                          child: Text(
                            '${selected.title} · ${selected.currentValue.round()} of ${selected.targetValue.round()} days · Food hints',
                            key: ValueKey(selected.id),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: sc.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: sc.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_confettiSeed > 0)
          Positioned(
            top: -12,
            child: SiqueCelebrationConfetti(
              key: ValueKey('weekly_challenge_confetti_$_confettiSeed'),
            ),
          ),
      ],
    );
  }
}

class _ChallengeRingTile extends StatelessWidget {
  const _ChallengeRingTile({
    super.key,
    required this.index,
    required this.challenge,
    required this.color,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final int index;
  final WeeklyChallengeModel challenge;
  final Color color;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final progress = challenge.targetValue.round() > 0
        ? (challenge.currentValue.round() / challenge.targetValue.round())
              .clamp(0.0, 1.0)
        : 0.0;

    final done = challenge.currentValue.round();
    final target = challenge.targetValue.round();
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '${challenge.title}: $done of $target days completed',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedScale(
                      scale: isSelected ? 1.08 : 0.96,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: AppMotion.stitchSpring,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: MediaQuery.disableAnimationsOf(context)
                              ? progress
                              : 0.0,
                          end: progress,
                        ),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppMotion.ringFill +
                                  Duration(milliseconds: index * 45),
                        curve: AppMotion.easeOut,
                        builder: (context, animatedProgress, _) {
                          return RepaintBoundary(
                            child: CustomPaint(
                              size: const Size(68, 68),
                              painter: _FitnessRingPainter(
                                progress: animatedProgress.clamp(0.0, 1.0),
                                trackColor: sc.cardElevated,
                                progressColor: isSelected
                                    ? color
                                    : color.withValues(alpha: 0.72),
                                sheenColor: sc.cardSurface.withValues(
                                  alpha: 0.45,
                                ),
                                isDark:
                                    Theme.of(context).brightness ==
                                    Brightness.dark,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (done >= target && target > 0)
                          SiqueAnimatedCheckmark(
                            size: 18,
                            color: color,
                            strokeWidth: 2.3,
                          )
                        else
                          Icon(icon, size: 16, color: color),
                        const SizedBox(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SiqueRollingDigits(
                              text: '$done/$target',
                              numericValue: done.toDouble(),
                              style: AppTypography.numericCaption.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: sc.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                challenge.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? sc.textPrimary : sc.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedScale(
                scale: isSelected ? 1.0 : 0.0,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.fast,
                curve: AppMotion.stitchSpring,
                child: AnimatedOpacity(
                  opacity: isSelected ? 1.0 : 0.0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppMotion.micro,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FitnessRingPainter extends CustomPainter {
  const _FitnessRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.sheenColor,
    required this.isDark,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final Color sheenColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 6.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arcRect = Rect.fromCircle(center: center, radius: radius);
      const startAngle = -1.5707963267948966; // -pi / 2
      const fullSweep = 6.283185307179586; // 2 * pi
      canvas.drawArc(
        arcRect,
        startAngle,
        fullSweep * progress,
        false,
        progressPaint,
      );

      // Crisp leading tip highlight dot while sweeping toward completion.
      if (progress > 0.04 && progress < 0.999) {
        final tipAngle = startAngle + fullSweep * progress;
        final tipOffset = Offset(
          center.dx + math.cos(tipAngle) * radius,
          center.dy + math.sin(tipAngle) * radius,
        );
        canvas.drawCircle(
          tipOffset,
          strokeWidth * 0.65,
          Paint()..color = progressColor.withValues(alpha: 0.25),
        );
        canvas.drawCircle(
          tipOffset,
          strokeWidth * 0.25,
          Paint()
            ..color = isDark
                ? Colors.white.withValues(alpha: 0.9)
                : progressColor.withValues(alpha: 0.95),
        );
      }

      // Flat stroke-sheen sweep when ring reaches completion (no glow / blur).
      if (progress >= 0.999) {
        final sheenPaint = Paint()
          ..color = sheenColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          arcRect,
          startAngle + fullSweep * 0.08,
          fullSweep * 0.24,
          false,
          sheenPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FitnessRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.sheenColor != sheenColor ||
      oldDelegate.isDark != isDark;
}

/// Card representing a single active behavioral, food-gap, or wildcard challenge.
class WeeklyChallengeCard extends ConsumerWidget {
  const WeeklyChallengeCard({
    super.key,
    required this.challenge,
    this.embedded = false,
  });

  final WeeklyChallengeModel challenge;
  final bool embedded;

  IconData _iconForType(ChallengeType type) {
    if (challenge.isWildcard) return Icons.bolt_rounded;
    switch (type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return Icons.fitness_center_rounded;
      case ChallengeType.fiberBuilder:
        return Icons.grass_rounded;
      case ChallengeType.produceBooster:
        return Icons.eco_rounded;
      case ChallengeType.micronutrientFix:
        return Icons.science_rounded;
      case ChallengeType.scaleCadence:
        return Icons.monitor_weight_outlined;
      case ChallengeType.trainingConsistency:
        return Icons.directions_run_rounded;
      case ChallengeType.nightCapTamer:
        return Icons.nightlight_round;
      case ChallengeType.recompMeasure:
        return Icons.straighten_rounded;
    }
  }

  Color _colorForType(SiqueColors sc, ChallengeType type) {
    if (challenge.isWildcard) return sc.warning;
    switch (type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return sc.protein;
      case ChallengeType.fiberBuilder:
        return sc.expenditure;
      case ChallengeType.produceBooster:
        return sc.carbs;
      case ChallengeType.micronutrientFix:
        return sc.neutralInfo;
      case ChallengeType.scaleCadence:
        return sc.calories;
      case ChallengeType.trainingConsistency:
        return sc.caloriesSecondary;
      case ChallengeType.nightCapTamer:
        return sc.trendWeight;
      case ChallengeType.recompMeasure:
        return sc.success;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final themeColor = _colorForType(sc, challenge.type);
    final iconData = _iconForType(challenge.type);
    final isDone = challenge.isFulfilled;
    final progress = challenge.progressFraction;
    final db = ref.watch(databaseProvider);
    final profile = ref.watch(userProfileProvider);

    final inlineHints = ref.watch(challengeWholeFoodHintsProvider(challenge));

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDone)
              const SiqueTrophyRingIllustration(size: 36)
            else
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.14),
                  borderRadius: AppRadii.mdBorderRadius,
                ),
                child: Icon(iconData, size: 20, color: themeColor),
              ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        challenge.title,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (challenge.isWildcard)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: sc.warning.withValues(alpha: 0.18),
                            borderRadius: AppRadii.smBorderRadius,
                            border: Border.all(
                              color: sc.warning.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            'WILDCARD',
                            style: AppTypography.labelSmall.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sc.warning,
                            ),
                          ),
                        ),
                      if (isDone)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: themeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 13,
                                color: sc.textPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'COMPLETED',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sc.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    challenge.description,
                    style: AppTypography.bodySmall.copyWith(
                      color: sc.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (inlineHints.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final hint in inlineHints)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.smBorderRadius,
                    border: Border.all(color: sc.cardBorder),
                  ),
                  child: Text(
                    '${WholeFoodHintService.shortFoodName(hint.name)} · ${hint.badge}',
                    style: AppTypography.labelSmall.copyWith(
                      fontSize: 11,
                      color: sc.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),

        // Progress Bar
        SiqueAnimatedBar(
          fraction: progress,
          color: themeColor,
          trackColor: sc.cardElevated,
          thickness: 7,
          borderRadius: BorderRadius.circular(6),
          semanticLabel: '${challenge.title} progress',
        ),
        const SizedBox(height: 10),

        // Progress Metric, 7-Day Dot Strip & Auto-Synced Actions
        _buildFooterStrip(context, ref, db, profile, themeColor, isDone),
      ],
    );

    if (embedded) {
      return content;
    }

    return SiqueTonalCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadii.cardLarge,
      borderColor: isDone ? sc.success.withValues(alpha: 0.5) : sc.cardBorder,
      child: content,
    );
  }

  Widget _buildFooterStrip(
    BuildContext context,
    WidgetRef ref,
    AppDatabase db,
    UserProfile profile,
    Color themeColor,
    bool isDone,
  ) {
    final sc = context.sc;
    final dots = ref.watch(challengeCompletionDotsProvider(challenge));
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final supportsFoods =
        !challenge.isWildcard &&
        ((challenge.hintFoodIds != null && challenge.hintFoodIds!.isNotEmpty) ||
            challenge.ruleKind == 'food_gap' ||
            challenge.type == ChallengeType.proteinAnchor ||
            challenge.type == ChallengeType.proteinVolume ||
            challenge.type == ChallengeType.fiberBuilder ||
            challenge.type == ChallengeType.produceBooster ||
            challenge.type == ChallengeType.micronutrientFix);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${challenge.currentValue.toStringAsFixed(challenge.currentValue % 1 == 0 ? 0 : 1)} / ${challenge.targetValue.toStringAsFixed(challenge.targetValue % 1 == 0 ? 0 : 1)} ${challenge.unit} · Auto-synced',
                  style: AppTypography.numericCaption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: sc.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(7, (i) {
                final hit = i < dots.length && dots[i];
                final wd = (challenge.weekStartDate.weekday - 1 + i) % 7;
                return Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hit ? themeColor : sc.cardElevated,
                          border: Border.all(
                            color: hit ? themeColor : sc.cardBorder,
                            width: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dayLabels[wd],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: sc.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (supportsFoods)
              SiqueBouncy(
                key: Key('challenge_foods_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Foods that fix this',
                onTap: () =>
                    _showFixingFoodsSheet(context, db, profile, themeColor),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.restaurant_rounded,
                        size: 14,
                        color: sc.textPrimary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Foods that fix this',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: sc.textPrimary,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!isDone) ...[
              SiqueBouncy(
                key: Key('challenge_swap_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Swap challenge',
                onTap: () async {
                  final hadZeroProgress = challenge.currentValue == 0;
                  if (!hadZeroProgress) {
                    final confirmed = await _confirmSlotReplace(
                      context,
                      title: 'Swap active challenge?',
                      body:
                          'You already have progress on this challenge. Swapping will replace it within the same slot.',
                      actionLabel: 'Swap',
                    );
                    if (!confirmed || !context.mounted) return;
                  }
                  final notifier = ref.read(weeklyChallengesProvider.notifier);
                  final result = notifier.swapChallenge(challenge.id);
                  if (result != null && context.mounted) {
                    showSiqueSnackBar(
                      context,
                      'Swapped "${challenge.title}"',
                      aboveDock: true,
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: sc.activeBlue,
                        onPressed: () {
                          notifier.restoreReplacedChallenge(
                            previous: result.previous,
                            replacementId: result.replacementId,
                          );
                        },
                      ),
                    );
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_horiz_rounded,
                        size: 14,
                        color: sc.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Swap',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: sc.textSecondary,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SiqueBouncy(
                key: Key('challenge_not_for_me_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Not for me, retire challenge',
                onTap: () async {
                  final hadZeroProgress = challenge.currentValue == 0;
                  if (!hadZeroProgress) {
                    final confirmed = await _confirmSlotReplace(
                      context,
                      title: 'Hide this challenge?',
                      body:
                          'We will retire this challenge until you reset hidden challenges in Settings and refill this slot.',
                      actionLabel: 'Not for me',
                    );
                    if (!confirmed || !context.mounted) return;
                  }
                  final notifier = ref.read(weeklyChallengesProvider.notifier);
                  final result = notifier.notForMeChallenge(challenge.id);
                  if (result != null && context.mounted) {
                    showSiqueSnackBar(
                      context,
                      'Hidden "${challenge.title}"',
                      aboveDock: true,
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: sc.activeBlue,
                        onPressed: () {
                          notifier.restoreReplacedChallenge(
                            previous: result.previous,
                            replacementId: result.replacementId,
                            unretireTemplate: true,
                          );
                        },
                      ),
                    );
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.visibility_off_outlined,
                        size: 14,
                        color: sc.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Not for me',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: sc.textMuted,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Future<bool> _confirmSlotReplace(
    BuildContext context, {
    required String title,
    required String body,
    required String actionLabel,
  }) async {
    final confirmed = await showSiqueDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.sc.cardSurface,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _showFixingFoodsSheet(
    BuildContext context,
    AppDatabase db,
    UserProfile profile,
    Color themeColor,
  ) {
    final foods = WholeFoodHintService.suggestFixingFoods(
      db,
      challenge,
      dietType: profile.dietType,
      userAllergies: profile.allergies,
    ).take(3).toList();

    showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.sc.cardSurface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.topXlBorderRadius,
      ),
      builder: (ctx) {
        final sheetSc = ctx.sc;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                  Text(
                    'Top Foods for ${challenge.title}',
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (foods.isEmpty)
                    Text(
                      'Log matching whole foods to fill your rings.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        color: sheetSc.textSecondary,
                      ),
                    )
                  else
                    for (final f in foods)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: themeColor.withValues(alpha: 0.16),
                          child: Icon(
                            Icons.bolt_rounded,
                            color: themeColor,
                            size: 18,
                          ),
                        ),
                        title: Text(f.name, style: AppTypography.titleSmall),
                        trailing: Text(
                          f.badge,
                          style: AppTypography.labelMedium.copyWith(
                            color: themeColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 14,
                          color: sheetSc.textMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          kDietAllergenDisclaimerText,
                          style: AppTypography.bodySmall.copyWith(
                            color: sheetSc.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
