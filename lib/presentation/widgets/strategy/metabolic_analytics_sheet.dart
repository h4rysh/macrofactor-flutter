import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/body_measurements_sheet.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_driver_summary_card.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_container_route.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Drill-down analytics modal presenting adaptive expenditure & weight series,
/// all-signal driver transparency with 1-tap excluded-day override, and
/// anthropometric tracking.
class MetabolicAnalyticsSheet extends ConsumerWidget {
  const MetabolicAnalyticsSheet({super.key, this.isFullScreen = false});

  final bool isFullScreen;

  static final DateFormat _shortDateFmt = DateFormat('MMM d');

  /// Opens [MetabolicAnalyticsSheet] as a modal bottom sheet.
  static Future<void> show(BuildContext context) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MetabolicAnalyticsSheet(),
    );
  }

  /// Opens [MetabolicAnalyticsSheet] as a full-screen origin-anchored route.
  static Route<void> route({
    Rect? sourceRect,
    BorderRadius? sourceBorderRadius,
    Color? sourceColor,
  }) {
    return SiqueContainerRoute<void>(
      sourceRect: sourceRect,
      sourceBorderRadius: sourceBorderRadius ?? AppRadii.cardLarge,
      sourceColor: sourceColor,
      builder: (_) => const MetabolicAnalyticsSheet(isFullScreen: true),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final exp = ref.watch(expenditureStateProvider);
    final historySeries = ref.watch(expenditureHistorySeriesProvider);
    final trendSeries = ref.watch(weightTrendSeriesProvider);
    final driverSummary = ref.watch(expenditureDriverSummaryProvider);
    final profile = ref.watch(userProfileProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);

    final weightUnit = UnitFormatter.weightUnit(useLbs: useImperial);
    double toDisplayWeight(double kg) =>
        useImperial ? UnitFormatter.kgToLbs(kg) : kg;

    final contentColumn = Column(
      mainAxisSize: isFullScreen ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isFullScreen) ...[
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
                const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Metabolic Analytics',
                            style: AppTypography.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Based on weight & intake trend',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: sc.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: sc.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: sc.cardBorder),
        ],
        Flexible(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isFullScreen) ...[
                  Text(
                    'Based on weight & intake trend',
                    style: AppTypography.bodySmall.copyWith(
                      color: sc.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                // 1. Expenditure Trend Series Chart
                SiqueTonalCard(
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
                              color: sc.expenditure,
                              letterSpacing: 0.8,
                            ),
                          ),
                          MetabolicPillTag(
                            label: '${(exp.confidence * 100).round()}% conf',
                            color: sc.expenditure,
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
                            final sigma = math.sqrt(math.max(0.0, r.variance));
                            final parsed = DateTime.tryParse(r.date);
                            return ChartSeriesPoint(
                              dateLabel: parsed != null
                                  ? _shortDateFmt.format(parsed)
                                  : r.date,
                              value: r.expenditureKcal,
                              bandLow: r.expenditureKcal - sigma,
                              bandHigh: r.expenditureKcal + sigma,
                            );
                          }).toList(),
                          accentColor: sc.expenditure,
                          unitLabel: 'kcal',
                          decimals: 0,
                        )
                      else
                        Text(
                          'Log 2+ days to plot history.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: sc.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Weight Trend Series Chart
                SiqueTonalCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WEIGHT TREND',
                        style: AppTypography.labelSmall.copyWith(
                          color: sc.trendWeight,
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
                              .map(
                                (p) => ChartSeriesPoint(
                                  dateLabel: _shortDateFmt.format(p.date),
                                  value: toDisplayWeight(p.trendWeightKg),
                                  bandLow: toDisplayWeight(p.noiseMinKg),
                                  bandHigh: toDisplayWeight(p.noiseMaxKg),
                                  scatterValue: toDisplayWeight(
                                    p.scaleWeightKg,
                                  ),
                                ),
                              )
                              .toList(),
                          accentColor: sc.trendWeight,
                          unitLabel: weightUnit,
                          decimals: 1,
                          targetLineValue: toDisplayWeight(
                            profile.targetWeightKg,
                          ),
                          targetLineLabel:
                              'Target: ${toDisplayWeight(profile.targetWeightKg).toStringAsFixed(1)} $weightUnit',
                        )
                      else
                        Text(
                          'Log 2+ weigh-ins to see trend.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: sc.textSecondary,
                          ),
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
              ],
            ),
          ),
        ),
      ],
    );

    if (isFullScreen) {
      return Scaffold(
        backgroundColor: sc.background,
        appBar: AppBar(
          backgroundColor: sc.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back_rounded, color: sc.textPrimary),
          ),
          title: Text(
            'Metabolic Analytics',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleMedium.copyWith(color: sc.textPrimary),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: sc.cardBorder),
          ),
        ),
        body: SafeArea(top: false, child: contentColumn),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: sc.background,
          borderRadius: AppRadii.topXlBorderRadius,
          border: Border.all(color: sc.cardBorder, width: 0.8),
        ),
        child: SafeArea(top: false, child: contentColumn),
      ),
    );
  }
}
