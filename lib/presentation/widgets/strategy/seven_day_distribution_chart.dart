import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/algorithms/week_rebalance_helper.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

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
      AppHaptics.selectionClick();
      setState(() => _selectedDayIndex = idx);
      final day = days[idx];
      SemanticsService.sendAnnouncement(
        View.of(context),
        '${day.dayName}: ${day.calories.round()} calories',
        TextDirection.ltr,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final program = ref.watch(weeklyMacroProgramProvider);
    final days = program.days;
    if (days.isEmpty) {
      return const SizedBox.shrink();
    }

    final db = ref.watch(databaseProvider);
    final now = ref.watch(clockProvider)();
    ref.watch(foodLogsRevisionProvider);
    final dayCompletions = ref.watch(dayCompletionsProvider);
    final challenges = ref.watch(weeklyChallengesProvider);

    final dailySummaries = db.getDailyFoodLogSummaries();
    final loggedByDate = <String, double>{
      for (final entry in dailySummaries.entries)
        entry.key: entry.value.calories,
    };
    final weekMonday = WeekRebalanceHelper.mondayOfWeek(now);
    final wildcardDates = WeekRebalanceHelper.findCompletedLowCalWildcardDates(
      db,
      challenges,
      weekMonday: weekMonday,
      loggedCaloriesByDate: loggedByDate,
    );
    final summary = WeekRebalanceHelper.compute(
      program: program,
      currentDate: now,
      loggedCaloriesByDate: loggedByDate,
      dayCompletions: dayCompletions,
      completedLowCalWildcardDates: wildcardDates,
    );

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
    final maxCal = allCalValues.fold<double>(0.0, max);
    final minCal = allCalValues.fold<double>(9999.0, min);
    final range = max(maxCal - minCal, 250.0);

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
                    '7-DAY ENERGY ALLOCATION',
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.cardElevated,
                      borderRadius: AppRadii.smBorderRadius,
                    ),
                    child: Text(
                      program.allocationType.displayName,
                      style: AppTypography.labelSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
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
                color: AppColors.calories.withValues(alpha: 0.35),
                borderColor: AppColors.calories.withValues(alpha: 0.7),
                label: 'Planned',
              ),
              const _LegendDot(
                color: AppColors.calories,
                label: 'Logged',
              ),
              if (hasWildcardDay)
                const _LegendDot(
                  color: AppColors.expenditure,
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
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragDown: (d) => _handleScrub(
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

                      final plannedFactor =
                          (0.35 + (0.65 * ((day.calories - minCal) / range)))
                              .clamp(0.22, 1.0);
                      final loggedFactor = stats.loggedKcal <= 0
                          ? 0.0
                          : (0.20 +
                                  (0.80 *
                                      ((stats.loggedKcal - minCal) / range)))
                              .clamp(0.14, 1.0);
                      final isOverBudget =
                          stats.loggedKcal > day.calories * 1.05;
                      final loggedColor = stats.isCompletedWildcardBonusDay
                          ? AppColors.expenditure
                          : isOverBudget
                              ? AppColors.calmOverBudget
                              : AppColors.calories;

                      return Expanded(
                        child: Semantics(
                          button: true,
                          selected: isSelected,
                          label:
                              '${day.dayName}: planned ${day.calories.round()} kcal, logged ${stats.loggedKcal.round()} kcal',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              AppHaptics.selectionClick();
                              setState(() => _selectedDayIndex = idx);
                            },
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
                                            ? AppColors.caloriesSecondary
                                            : AppColors.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Stack(
                                      alignment: Alignment.bottomCenter,
                                      children: [
                                        // Planned target bar (reference shell)
                                        FractionallySizedBox(
                                          heightFactor: plannedFactor,
                                          widthFactor: 1.0,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: hasLoggedInWeek
                                                  ? (isWorkout
                                                      ? AppColors.calories
                                                          .withValues(
                                                              alpha: 0.22)
                                                      : AppColors.cardElevated)
                                                  : (isSelected
                                                      ? AppColors.calories
                                                      : isWorkout
                                                          ? AppColors.calories
                                                              .withValues(
                                                                  alpha: 0.45)
                                                          : AppColors
                                                              .cardElevated),
                                              borderRadius:
                                                  AppRadii.smBorderRadius,
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.textPrimary
                                                    : hasLoggedInWeek
                                                        ? AppColors.calories
                                                            .withValues(
                                                                alpha: 0.45)
                                                        : Colors.transparent,
                                                width: isSelected ? 1.5 : 1.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                        // Logged overlay bar
                                        if (loggedFactor > 0)
                                          FractionallySizedBox(
                                            heightFactor: loggedFactor,
                                            widthFactor: 0.64,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: loggedColor,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                            ),
                                          ),
                                      ],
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
                                          const Icon(
                                            Icons.bolt_rounded,
                                            size: 10,
                                            color: AppColors.expenditure,
                                          ),
                                        ] else if (isWorkout) ...[
                                          Container(
                                            width: 4,
                                            height: 4,
                                            decoration: const BoxDecoration(
                                              color: AppColors.calories,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                        ],
                                        Text(
                                          day.dayName.substring(0, 3),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: isSelected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: isSelected
                                                ? AppColors.textPrimary
                                                : AppColors.textSecondary,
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
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),

          // Detail Card for Selected Day
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: AppRadii.lgBorderRadius,
              border: Border.all(color: AppColors.cardBorder, width: 1),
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
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: selectedDay.isWorkoutDay
                                  ? AppColors.calories.withValues(alpha: 0.15)
                                  : AppColors.cardElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              selectedDay.isWorkoutDay ? 'WORKOUT' : 'REST',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: selectedDay.isWorkoutDay
                                    ? AppColors.calories
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (selectedDayStats.isCompletedWildcardBonusDay)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.expenditure
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'WILDCARD BONUS',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.expenditure,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'P: ${selectedDay.proteinGrams.round()}g • F: ${selectedDay.fatGrams.round()}g • C: ${selectedDay.carbsGrams.round()}g',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (selectedDayStats.loggedKcal > 0) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Logged: ${selectedDayStats.loggedKcal.round()} kcal',
                          style: AppTypography.numericCaption.copyWith(
                            color: selectedDayStats.isCompletedWildcardBonusDay
                                ? AppColors.expenditure
                                : AppColors.textPrimary,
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
                    child: Text(
                      '${selectedDay.calories.round()} kcal',
                      style: AppTypography.titleLarge.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.calories,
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
              semanticLabel: 'Rebalance Week',
              onTap: () {
                ref
                    .read(weeklyMacroProgramProvider.notifier)
                    .applyMidWeekRebalance(
                      consumedCaloriesSoFar: summary.effectiveConsumedForEngine,
                      completedDaysCount: summary.completedCountForEngine,
                      excludedWildcardSavingsKcal:
                          summary.excludedWildcardSavingsKcal,
                    );
                final updated = ref.read(weeklyMacroProgramProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Remaining days rebalanced to ${updated.dailyAverageCalories.round()} kcal/day',
                    ),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.activeBlue.withValues(alpha: 0.14),
                  borderRadius: AppRadii.pillBorderRadius,
                  border: Border.all(
                    color: AppColors.activeBlue.withValues(alpha: 0.45),
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    const Icon(
                      Icons.balance_rounded,
                      size: 16,
                      color: AppColors.activeBlueText,
                    ),
                    Text(
                      'Rebalance Week',
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.activeBlueText,
                      ),
                    ),
                    Text(
                      '(${summary.effectiveDeviationKcal >= 0 ? '+' : ''}${summary.effectiveDeviationKcal.round()} kcal)',
                      style: AppTypography.numericCaption.copyWith(
                        color: AppColors.textSecondary,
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
              const Icon(
                Icons.check_circle_outline_rounded,
                size: 14,
                color: AppColors.carbs,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  summary.excludedWildcardSavingsKcal > 0
                      ? 'Wildcard bonus savings (${summary.excludedWildcardSavingsKcal.round()} kcal) are protected from rebalance.'
                      : 'Your 7-day total matches your weekly calorie goal.',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    color: AppColors.textSecondary,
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

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadii.cardLarge,
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.xl),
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
            color: AppColors.textSecondary,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
