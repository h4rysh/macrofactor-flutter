import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/presentation/providers/workout_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';

/// Section 2: 2x2 Hero Workout Stats Grid displaying Total Workouts,
/// Workout Minutes, Average Duration, and Active Calories Burned.
class WorkoutStatsHeroGrid extends ConsumerWidget {
  const WorkoutStatsHeroGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final stats = ref.watch(workoutStatsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Workout & Training Stats',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: sc.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SiqueBadge(
              label: stats.totalWorkouts > 0
                  ? '${stats.totalWorkouts} Synced'
                  : '0 Synced',
              color: sc.trendWeight,
              icon: Icons.fitness_center_rounded,
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final stackSingleColumn =
                textScale >= 1.5 || constraints.maxWidth < 340;
            final kcalFmt = NumberFormat('#,##0');

            final cards = [
              _buildStatCard(
                sc: sc,
                key: const Key('hero_stat_total_workouts'),
                title: 'Total Workouts',
                value: kcalFmt.format(stats.totalWorkouts),
                subtitle: 'All sources',
                icon: Icons.fitness_center_rounded,
                accentColor: sc.activeBlue,
              ),
              _buildStatCard(
                sc: sc,
                key: const Key('hero_stat_training_time'),
                title: 'Workout Minutes',
                value: stats.totalDurationMinutes >= 60
                    ? '${(stats.totalDurationMinutes / 60).toStringAsFixed(1)}h'
                    : '${stats.totalDurationMinutes}m',
                subtitle:
                    '${kcalFmt.format(stats.totalDurationMinutes)} mins total',
                icon: Icons.timer_outlined,
                accentColor: sc.expenditure,
              ),
              _buildStatCard(
                sc: sc,
                key: const Key('hero_stat_avg_duration'),
                title: 'Average Duration',
                value: '${stats.roundedAverageDurationMinutes}m',
                subtitle: 'Per workout',
                icon: Icons.timelapse_rounded,
                accentColor: sc.protein,
              ),
              _buildStatCard(
                sc: sc,
                key: const Key('hero_stat_active_calories'),
                title: 'Active Calories',
                value: kcalFmt.format(stats.totalCaloriesBurned.round()),
                subtitle:
                    'Avg ${kcalFmt.format(stats.roundedAverageCaloriesBurned)} kcal',
                icon: Icons.local_fire_department_rounded,
                accentColor: sc.calories,
              ),
            ];

            if (stackSingleColumn) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    cards[i],
                  ],
                ],
              );
            }

            return Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 10),
                      Expanded(child: cards[1]),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[2]),
                      const SizedBox(width: 10),
                      Expanded(child: cards[3]),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required SiqueColors sc,
    required Key key,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: sc.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              color: sc.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
