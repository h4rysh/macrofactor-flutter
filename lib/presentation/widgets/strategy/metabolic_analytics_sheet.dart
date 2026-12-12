import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/apple_sheet_grabber.dart';
import 'package:sique/presentation/widgets/body_measurements_sheet.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_driver_summary_card.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Drill-down analytics modal presenting adaptive expenditure & weight series,
/// all-signal driver transparency with 1-tap excluded-day override,
/// anthropometric tracking, an interactive pace simulator, and training/fasting/step telemetry.
class MetabolicAnalyticsSheet extends ConsumerWidget {
  const MetabolicAnalyticsSheet({super.key});

  /// Opens [MetabolicAnalyticsSheet] as a modal bottom sheet.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MetabolicAnalyticsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exp = ref.watch(expenditureStateProvider);
    final historySeries = ref.watch(expenditureHistorySeriesProvider);
    final trendSeries = ref.watch(weightTrendSeriesProvider);
    final driverSummary = ref.watch(expenditureDriverSummaryProvider);
    final profile = ref.watch(userProfileProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);
    final fast = ref.watch(fastingSessionProvider);
    final workouts = ref.watch(workoutSessionsProvider);
    ref.watch(biometricsRevisionProvider);
    final db = ref.watch(databaseProvider);
    final now = ref.watch(clockProvider)();

    final weightUnit = UnitFormatter.weightUnit(useLbs: useImperial);
    double toDisplayWeight(double kg) =>
        useImperial ? UnitFormatter.kgToLbs(kg) : kg;

    final start7Str = DateFormat('yyyy-MM-dd')
        .format(DateTime(now.year, now.month, now.day - 7));
    final start21Str = DateFormat('yyyy-MM-dd')
        .format(DateTime(now.year, now.month, now.day - 21));
    final endStr = DateFormat('yyyy-MM-dd').format(now);
    final stepEntries21 = db.biometricsDao.getStepsRange(start21Str, endStr);
    final validSteps21 =
        stepEntries21.where((e) => e.steps != null && e.steps! > 0).toList();
    final validSteps7 =
        validSteps21.where((e) => e.date.compareTo(start7Str) >= 0).toList();
    final avgSteps7 = validSteps7.isEmpty
        ? null
        : validSteps7.fold<int>(0, (s, e) => s + e.steps!) / validSteps7.length;
    final avgSteps21 = validSteps21.isEmpty
        ? null
        : validSteps21.fold<int>(0, (s, e) => s + e.steps!) /
            validSteps21.length;

    final weekAgo = DateTime(now.year, now.month, now.day - 7);
    final weekWorkouts =
        workouts.where((w) => !w.startTime.isBefore(weekAgo)).toList();
    final weekWorkoutKcal = weekWorkouts.fold<double>(
      0.0,
      (sum, w) =>
          sum +
          (w.caloriesBurned > 0 ? w.caloriesBurned : w.durationMinutes * 5.0),
    );
    final weekWorkoutMins =
        weekWorkouts.fold<int>(0, (sum, w) => sum + w.durationMinutes);
    final recentFasts = db.fastingDao.getRecentFasts(limit: 14);
    final completedFasts7d = recentFasts
        .where((f) =>
            (f.state == 'completed' || f.actualEndTime != null) &&
            !f.startTime.isBefore(weekAgo))
        .length;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: AppRadii.topXlBorderRadius,
          border: Border.all(color: AppColors.cardBorder, width: 0.8),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppleSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Metabolic Analytics',
                                style: AppTypography.titleLarge,
                              ),
                              SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Physics-anchored burn, trend trajectory & signal drivers',
                                style: AppTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.cardBorder),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Expenditure Trend Series Chart
                      SiqueTonalCard(
                        borderColor:
                            AppColors.expenditure.withValues(alpha: 0.28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'ADAPTIVE EXPENDITURE',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.expenditure,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                MetabolicPillTag(
                                  label:
                                      '${(exp.confidence * 100).round()}% conf',
                                  color: AppColors.expenditure,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${exp.expenditureKcal.round()} kcal / day',
                                style: AppTypography.numericMedium,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (historySeries.length >= 2)
                              MetabolicSeriesChart(
                                points: historySeries.map((r) {
                                  final sigma =
                                      math.sqrt(math.max(0.0, r.variance));
                                  final parsed = DateTime.tryParse(r.date);
                                  return ChartSeriesPoint(
                                    dateLabel: parsed != null
                                        ? DateFormat('MMM d').format(parsed)
                                        : r.date,
                                    value: r.expenditureKcal,
                                    bandLow: r.expenditureKcal - sigma,
                                    bandHigh: r.expenditureKcal + sigma,
                                  );
                                }).toList(),
                                accentColor: AppColors.expenditure,
                                unitLabel: 'kcal',
                                decimals: 0,
                              )
                            else
                              const Text(
                                'Log at least 2 complete days to plot expenditure history.',
                                style: AppTypography.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 2. Weight Trend Series Chart
                      SiqueTonalCard(
                        borderColor:
                            AppColors.trendWeight.withValues(alpha: 0.28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'WEIGHT TREND',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.trendWeight,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (trendSeries.isNotEmpty)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${toDisplayWeight(trendSeries.last.trendWeightKg).toStringAsFixed(1)} $weightUnit trend',
                                  style: AppTypography.numericMedium,
                                ),
                              )
                            else
                              const Text(
                                'No weigh-ins logged yet',
                                style: AppTypography.titleMedium,
                              ),
                            const SizedBox(height: AppSpacing.md),
                            if (trendSeries.length >= 2)
                              MetabolicSeriesChart(
                                points: trendSeries
                                    .map((p) => ChartSeriesPoint(
                                          dateLabel: DateFormat('MMM d')
                                              .format(p.date),
                                          value:
                                              toDisplayWeight(p.trendWeightKg),
                                          bandLow:
                                              toDisplayWeight(p.noiseMinKg),
                                          bandHigh:
                                              toDisplayWeight(p.noiseMaxKg),
                                          scatterValue:
                                              toDisplayWeight(p.scaleWeightKg),
                                        ))
                                    .toList(),
                                accentColor: AppColors.trendWeight,
                                unitLabel: weightUnit,
                                decimals: 1,
                                targetLineValue:
                                    toDisplayWeight(profile.targetWeightKg),
                                targetLineLabel:
                                    'Target: ${toDisplayWeight(profile.targetWeightKg).toStringAsFixed(1)} $weightUnit',
                              )
                            else
                              const Text(
                                'Log at least 2 scale entries to view your smoothed trend.',
                                style: AppTypography.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 3. All-Signal Driver Summary & Excluded-Day Transparency
                      MetabolicDriverSummaryCard(
                        summary: driverSummary,
                        useImperial: useImperial,
                        onOverrideDay: (date) {
                          ref
                              .read(expenditureDriverSummaryProvider.notifier)
                              .overrideExcludedDayComplete(date);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 4. Anthropometrics Card
                      const AnthropometricsCard(),
                      const SizedBox(height: AppSpacing.md),

                      // 5. Interactive What-If Goal ETA Pace Simulator
                      WhatIfEtaSimulator(expenditureKcal: exp.expenditureKcal),
                      const SizedBox(height: AppSpacing.md),

                      // 6. Training / Fasting / Step Telemetry (Zero Water / Sleep / Fatigue)
                      SiqueTonalCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TRAINING, FASTING & STEP TELEMETRY',
                              style: AppTypography.labelSmall.copyWith(
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _TelemetryRow(
                              icon: Icons.fitness_center_rounded,
                              color: AppColors.calories,
                              title: 'Workouts (7d)',
                              value: weekWorkouts.isEmpty
                                  ? '0 sessions'
                                  : '${weekWorkouts.length} sessions · ${weekWorkoutKcal.round()} kcal',
                              subtitle: weekWorkoutMins > 0
                                  ? '$weekWorkoutMins active min factored into burn'
                                  : 'Workout energy computed on read',
                            ),
                            const Divider(
                                height: 20, color: AppColors.cardBorder),
                            _TelemetryRow(
                              icon: Icons.timer_outlined,
                              color: AppColors.trendWeight,
                              title: 'Fasting',
                              value: fast != null
                                  ? 'Active (${fast.protocol.displayName})'
                                  : '$completedFasts7d completed (7d)',
                              subtitle: driverSummary.intentionalFastDays > 0
                                  ? '${driverSummary.intentionalFastDays}d >=18h fasted windows calibrated'
                                  : 'Zero-intake >=18h fasts preserved in Kalman',
                            ),
                            const Divider(
                                height: 20, color: AppColors.cardBorder),
                            _TelemetryRow(
                              icon: Icons.directions_walk_rounded,
                              color: AppColors.activeBlueText,
                              title: 'Steps',
                              value: avgSteps7 != null
                                  ? '${NumberFormat('#,###').format(avgSteps7.round())} / day (7d)'
                                  : 'No step data synced',
                              subtitle: avgSteps21 != null
                                  ? '21d baseline: ${NumberFormat('#,###').format(avgSteps21.round())} steps/day'
                                  : 'Sync Health Connect to enable NEAT step prior',
                            ),
                          ],
                        ),
                      ),
                    ],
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

/// Interactive read-only pace simulator showing projected weekly deficit/surplus
/// and Goal ETA without mutating [userProfileProvider].
class WhatIfEtaSimulator extends ConsumerStatefulWidget {
  const WhatIfEtaSimulator({
    super.key,
    required this.expenditureKcal,
  });

  final double expenditureKcal;

  @override
  ConsumerState<WhatIfEtaSimulator> createState() => _WhatIfEtaSimulatorState();
}

class _WhatIfEtaSimulatorState extends ConsumerState<WhatIfEtaSimulator> {
  double? _pacePct;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final eta = ref.watch(goalEtaProjectionProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);

    if (profile.goalType == GoalType.maintenance || eta.atGoal) {
      return SiqueTonalCard(
        isElevated: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'WHAT-IF ETA SIMULATOR',
              style: AppTypography.labelSmall.copyWith(letterSpacing: 0.8),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              eta.atGoal
                  ? 'You are currently at your goal weight. Adjust your target weight to simulate a new pace.'
                  : 'Maintenance goal active — switch to Fat Loss or Muscle Gain to preview pace projections.',
              style: AppTypography.bodySmall,
            ),
          ],
        ),
      );
    }

    final pace =
        (_pacePct ?? profile.weeklyRateOfChangePct.abs()).clamp(0.25, 1.50);
    final wt = profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0;
    final remKg = (wt - profile.targetWeightKg).abs();
    final weeklyKg = (wt * pace / 100.0).clamp(0.10, 1.50);
    final simWeeks = remKg < 0.1 ? 0 : (remKg / weeklyKg).ceil().clamp(1, 260);
    final dailyDeltaKcal = (weeklyKg * 7700.0 / 7.0).round();
    final isFatLoss = profile.goalType == GoalType.fatLoss;
    final simDailyKcal = isFatLoss
        ? math.max(
            profile.calorieFloor,
            widget.expenditureKcal - dailyDeltaKcal,
          )
        : math.max(
            profile.calorieFloor,
            widget.expenditureKcal + dailyDeltaKcal,
          );
    final signedRateKg = isFatLoss ? -weeklyKg : weeklyKg;

    return SiqueTonalCard(
      isElevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'WHAT-IF ETA SIMULATOR',
                style: AppTypography.labelSmall.copyWith(letterSpacing: 0.8),
              ),
              Text(
                '${pace.toStringAsFixed(2)}%/wk · ~$simWeeks wks',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.activeBlueText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Slider(
            value: pace,
            min: 0.25,
            max: 1.50,
            divisions: 5,
            activeColor: AppColors.activeBlue,
            onChanged: (v) {
              AppHaptics.selectionClick();
              setState(() => _pacePct = v);
            },
          ),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                isFatLoss
                    ? 'Est. deficit: -$dailyDeltaKcal kcal/day'
                    : 'Est. surplus: +$dailyDeltaKcal kcal/day',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                '${simDailyKcal.round()} kcal/day (${UnitFormatter.formatWeeklyRate(signedRateKg, useLbs: useImperial)})',
                style: AppTypography.numericCaption.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  const _TelemetryRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: AppRadii.smBorderRadius,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(title, style: AppTypography.titleSmall),
                  Text(
                    value,
                    style: AppTypography.numericCaption.copyWith(color: color),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle, style: AppTypography.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
