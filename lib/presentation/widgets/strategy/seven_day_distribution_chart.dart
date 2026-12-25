import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/algorithms/week_rebalance_helper.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/ui_query_providers.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Interactive 7-day distribution bar chart showing Planned-vs-Logged daily
/// calorie allocation, weekly energy conservation, and wildcard-safe `Rebalance Week`.
class SevenDayDistributionChart extends ConsumerStatefulWidget {
  const SevenDayDistributionChart({
    super.key,
    this.embedded = false,
  });

  final bool embedded;

  @override
  ConsumerState<SevenDayDistributionChart> createState() =>
      _SevenDayDistributionChartState();
}

class _SevenDayDistributionChartState
    extends ConsumerState<SevenDayDistributionChart> {
  late int _selectedDayIndex;

  @override
  void initState() {
    super.initState();
    _selectedDayIndex = (ref.read(clockProvider)().weekday - 1).clamp(0, 6);
  }

  void _selectDay(BuildContext context, int idx, List<DayMacroTarget> days) {
    if (idx < 0 || idx >= days.length) return;
    if (idx == _selectedDayIndex) return;
    AppHaptics.selectionClick();
    setState(() => _selectedDayIndex = idx);
    final day = days[idx];
    SemanticsService.sendAnnouncement(
      View.of(context),
      '${day.dayName}: ${day.calories.round()} calories',
      Directionality.of(context),
    );
  }

  void _handleScrub(
    BuildContext context,
    Offset localPos,
    double width,
    List<DayMacroTarget> days,
  ) {
    if (width <= 0 || days.isEmpty) return;
    final barW = width / days.length;
    final idx = (localPos.dx / barW).floor().clamp(0, days.length - 1);
    if (idx != _selectedDayIndex) {
      _selectDay(context, idx, days);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final program = ref.watch(weeklyMacroProgramProvider);
    final days = program.days;
    if (days.isEmpty) {
      return const SizedBox.shrink();
    }

    final summary = ref.watch(sevenDayDistributionSummaryProvider);

    final orderedDays = [...days]
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    final selectedIdx = _selectedDayIndex.clamp(0, orderedDays.length - 1);
    final selectedDay = orderedDays[selectedIdx];
    final selectedDayStats = summary.days[selectedIdx];

    final allCalValues = <double>[
      for (final d in summary.days) ...[
        d.plannedKcal,
        if (d.loggedKcal > 0) d.loggedKcal,
      ],
    ];
    final scaleMax = max(allCalValues.fold<double>(0.0, max), 1.0);

    final hasLoggedInWeek = summary.days.any((d) => d.loggedKcal > 0);
    final hasWildcardDay =
        summary.days.any((d) => d.isCompletedWildcardBonusDay);

    final dayBreakdowns = summary.days
        .map((d) =>
            '${d.dayName}: planned ${d.plannedKcal.round()} kcal, logged ${d.loggedKcal.round()} kcal')
        .join('. ');
    final semanticsLabel =
        '7-Day Energy Allocation Chart. Total weekly calories: ${program.weeklyTotalCalories.round()} kcal. '
        'Selected day: ${selectedDay.dayName}, ${selectedDay.calories.round()} kcal. '
        'Daily breakdown: $dayBreakdowns';

    final content = Semantics(
      label: semanticsLabel,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '7-Day Calorie Split',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: sc.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Avg ${_formatWithCommas((program.weeklyTotalCalories / orderedDays.length).round())}',
                    style: AppTypography.numericSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: sc.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Planned vs Logged Legend
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LegendDot(
                color: sc.accent.withValues(alpha: 0.30),
                borderColor: sc.accent.withValues(alpha: 0.65),
                label: 'Planned',
              ),
              _LegendDot(
                color: sc.accent,
                label: 'Logged',
              ),
              if (hasWildcardDay)
                _LegendDot(
                  color: sc.accentStrong,
                  label: 'Wildcard Bonus',
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 7 Scrubbable / Tappable Planned-vs-Logged Bars
          LayoutBuilder(
            builder: (context, constraints) {
              final textExtra =
                  (MediaQuery.textScalerOf(context).scale(12) - 12)
                      .clamp(0.0, 36.0);
              return Semantics(
                label:
                    '7-day calorie distribution chart. Drag horizontally or tap a day bar to inspect.',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => _handleScrub(
                    context,
                    d.localPosition,
                    constraints.maxWidth,
                    orderedDays,
                  ),
                  onHorizontalDragUpdate: (d) => _handleScrub(
                    context,
                    d.localPosition,
                    constraints.maxWidth,
                    orderedDays,
                  ),
                  child: SizedBox(
                    height: 152 + textExtra,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(orderedDays.length, (idx) {
                        final day = orderedDays[idx];
                        final stats = summary.days[idx];
                        final isSelected = idx == selectedIdx;
                        final isWorkout = day.isWorkoutDay;

                        final safeDayCalories =
                            day.calories.isFinite ? day.calories : 0.0;
                        final plannedFactor =
                            (safeDayCalories / scaleMax).clamp(0.15, 1.0);
                        final loggedFactor = stats.loggedKcal <= 0
                            ? 0.0
                            : (stats.loggedKcal / scaleMax).clamp(0.06, 1.0);
                        final isOverBudget =
                            stats.loggedKcal > day.calories * 1.05;
                        final loggedColor = stats.isCompletedWildcardBonusDay
                            ? sc.accentStrong
                            : isOverBudget
                                ? sc.calmOverBudget
                                : sc.accent;

                        return Expanded(
                          child: Semantics(
                            button: true,
                            selected: isSelected,
                            label:
                                '${day.dayName}: planned ${day.calories.round()} kcal, logged ${stats.loggedKcal.round()} kcal',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () =>
                                  _selectDay(context, idx, orderedDays),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${day.calories.round()}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? sc.accent
                                              : sc.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: RepaintBoundary(
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(
                                            begin:
                                                MediaQuery.disableAnimationsOf(
                                                        context)
                                                    ? plannedFactor
                                                    : 0.08,
                                            end: plannedFactor,
                                          ),
                                          duration:
                                              MediaQuery.disableAnimationsOf(
                                                      context)
                                                  ? Duration.zero
                                                  : const Duration(
                                                          milliseconds: 280) +
                                                      Duration(
                                                        milliseconds: idx * 20,
                                                      ),
                                          curve: AppMotion.easeOut,
                                          builder: (context, animPlanned, _) {
                                            final animLogged = plannedFactor > 0
                                                ? (loggedFactor *
                                                        (animPlanned /
                                                            plannedFactor))
                                                    .clamp(0.0, 1.0)
                                                : 0.0;
                                            final isFullFill = animLogged >=
                                                (animPlanned * 0.94);
                                            return Stack(
                                              alignment: Alignment.bottomCenter,
                                              children: [
                                                // Planned target bar (background shell)
                                                FractionallySizedBox(
                                                  heightFactor: animPlanned
                                                      .clamp(0.04, 1.0),
                                                  widthFactor: 1.0,
                                                  child: AnimatedContainer(
                                                    duration: MediaQuery
                                                            .disableAnimationsOf(
                                                                context)
                                                        ? Duration.zero
                                                        : AppMotion.fast,
                                                    decoration: BoxDecoration(
                                                      color: hasLoggedInWeek
                                                          ? (isWorkout
                                                              ? sc.accent
                                                                  .withValues(
                                                                      alpha:
                                                                          0.16)
                                                              : sc.cardElevated)
                                                          : (isSelected
                                                              ? sc.accent
                                                              : isWorkout
                                                                  ? sc.accent
                                                                      .withValues(
                                                                          alpha:
                                                                              0.28)
                                                                  : sc.cardElevated),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                    ),
                                                  ),
                                                ),
                                                // Logged fill bar (full-width flush inside shell)
                                                if (loggedFactor > 0)
                                                  FractionallySizedBox(
                                                    heightFactor: animLogged
                                                        .clamp(0.04, 1.0),
                                                    widthFactor: 1.0,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              1.0),
                                                      child: Container(
                                                        decoration:
                                                            BoxDecoration(
                                                          color: loggedColor,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .vertical(
                                                            bottom: const Radius
                                                                .circular(7),
                                                            top:
                                                                Radius.circular(
                                                              isFullFill
                                                                  ? 7
                                                                  : 4,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                // Crisp planned outline & selected border on top
                                                IgnorePointer(
                                                  child: FractionallySizedBox(
                                                    heightFactor: animPlanned
                                                        .clamp(0.04, 1.0),
                                                    widthFactor: 1.0,
                                                    child: AnimatedContainer(
                                                      duration: MediaQuery
                                                              .disableAnimationsOf(
                                                                  context)
                                                          ? Duration.zero
                                                          : AppMotion.fast,
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                        border: Border.all(
                                                          color: isSelected
                                                              ? sc.accent
                                                              : hasLoggedInWeek
                                                                  ? sc.accent
                                                                      .withValues(
                                                                          alpha:
                                                                              0.32)
                                                                  : Colors
                                                                      .transparent,
                                                          width: isSelected
                                                              ? 1.5
                                                              : 1.0,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (stats
                                              .isCompletedWildcardBonusDay) ...[
                                            Icon(
                                              Icons.bolt_rounded,
                                              size: 10,
                                              color: sc.expenditure,
                                            ),
                                          ] else if (isWorkout) ...[
                                            Container(
                                              width: 4,
                                              height: 4,
                                              decoration: BoxDecoration(
                                                color: sc.accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                          ],
                                          Text(
                                            day.dayName.length >= 3
                                                ? day.dayName.substring(0, 3)
                                                : day.dayName,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w600,
                                              color: isSelected
                                                  ? sc.textPrimary
                                                  : sc.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),

          // Compact Single-Line Readout for Selected Day
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            selectedDay.dayName,
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: sc.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: selectedDay.isWorkoutDay
                                  ? sc.accentSoft
                                  : sc.cardSurface,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              selectedDay.isWorkoutDay ? 'WORKOUT' : 'REST',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: selectedDay.isWorkoutDay
                                    ? sc.activeBlueText
                                    : sc.textSecondary,
                              ),
                            ),
                          ),
                          if (selectedDayStats.isCompletedWildcardBonusDay)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: sc.accentSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'WILDCARD',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sc.activeBlueText,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${selectedDay.proteinGrams.round()}g P · ${selectedDay.carbsGrams.round()}g C · ${selectedDay.fatGrams.round()}g F',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: sc.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (selectedDayStats.loggedKcal > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Logged ${selectedDayStats.loggedKcal.round()} kcal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            color: sc.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: AnimatedCountText(
                      value: selectedDay.calories,
                      duration: AppMotion.micro,
                      formatter: (v) => '${_formatWithCommas(v.round())} kcal',
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: sc.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (summary.shouldShowRebalancePill) ...[
            const SizedBox(height: AppSpacing.md),
            SiqueBouncy(
              key: const Key('rebalance_week_pill'),
              haptic: SiqueHaptic.medium,
              scaleDown: 0.97,
              semanticLabel: 'Rebalance Week',
              onTap: () {
                ref
                    .read(weeklyMacroProgramProvider.notifier)
                    .applyMidWeekRebalance(
                      consumedCaloriesSoFar: summary.effectiveConsumedForEngine,
                      completedDaysCount: summary.completedCountForEngine,
                      excludedWildcardSavingsKcal:
                          summary.excludedWildcardSavingsKcal,
                      weekMonday: WeekRebalanceHelper.mondayOfWeek(
                        ref.read(clockProvider)(),
                      ),
                    );
                final updated = ref.read(weeklyMacroProgramProvider);
                showSiqueSnackBar(
                  context,
                  'Remaining days rebalanced to ${updated.dailyAverageCalories.round()} kcal/day',
                  aboveDock: true,
                );
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: sc.activeBlue.withValues(alpha: 0.14),
                  borderRadius: AppRadii.pillBorderRadius,
                  border: Border.all(
                    color: sc.activeBlue.withValues(alpha: 0.45),
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    Icon(
                      Icons.balance_rounded,
                      size: 16,
                      color: sc.activeBlueText,
                    ),
                    Text(
                      'Rebalance Week',
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: sc.activeBlueText,
                      ),
                    ),
                    Text(
                      '(${summary.effectiveDeviationKcal >= 0 ? '+' : ''}${summary.effectiveDeviationKcal.round()} kcal)',
                      style: AppTypography.numericCaption.copyWith(
                        color: sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.md),

          // Energy Conservation Proof Note
          Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 14,
                color: sc.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  summary.excludedWildcardSavingsKcal > 0
                      ? 'Wildcard savings (${summary.excludedWildcardSavingsKcal.round()} kcal) protected.'
                      : '7-day total matches your weekly goal.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 12,
                    color: sc.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (widget.embedded) {
      return content;
    }

    return SiqueTonalCard(
      borderRadius: AppRadii.cardLarge,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: content,
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border:
                borderColor != null ? Border.all(color: borderColor!) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: sc.textSecondary,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

String _formatWithCommas(int value) {
  final str = value.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final reverseIndex = str.length - i;
    if (i > 0 && reverseIndex % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return buffer.toString();
}
