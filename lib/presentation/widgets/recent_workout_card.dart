import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/providers/workout_providers.dart';
import 'package:sique/presentation/screens/health_sync_settings_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';

/// Section 4: Recent Hevy Workouts Feed container.
class RecentWorkoutsFeed extends ConsumerWidget {
  const RecentWorkoutsFeed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final workouts = ref.watch(recentWorkoutsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Recent Workouts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: sc.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${workouts.length} total',
              style: TextStyle(
                fontSize: 12,
                color: sc.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (workouts.isEmpty)
          const _EmptyWorkoutsCard()
        else
          Column(
            children: workouts
                .map((session) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RecentWorkoutCard(session: session),
                    ))
                .toList(),
          ),
      ],
    );
  }
}

class _EmptyWorkoutsCard extends StatelessWidget {
  const _EmptyWorkoutsCard();

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Container(
      key: const Key('recent_workouts_empty_state'),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        children: [
          Icon(
            Icons.fitness_center_outlined,
            size: 36,
            color: sc.textMuted,
          ),
          const SizedBox(height: 8),
          Text(
            'No workouts synced yet',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: sc.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Workouts synced from Health Connect, fitness apps, or logged manually will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const HealthSyncSettingsScreen(),
              ),
            ),
            icon: const Icon(Icons.sync_rounded, size: 16),
            label: const Text('Connect Health Connect'),
          ),
        ],
      ),
    );
  }
}

/// Card representing a single logged or synced workout session.
class RecentWorkoutCard extends StatelessWidget {
  const RecentWorkoutCard({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final formattedDate =
        DateFormat('EEE, MMM d • h:mm a').format(session.startTime);

    return Container(
      key: Key('recent_workout_card_${session.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  session.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _buildSourceBadge(sc),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            formattedDate,
            style: TextStyle(
              fontSize: 11,
              color: sc.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildMetricChip(
                sc: sc,
                icon: Icons.timer_outlined,
                text: session.formattedDuration,
                color: sc.expenditure,
              ),
              _buildMetricChip(
                sc: sc,
                icon: Icons.local_fire_department_rounded,
                text: '${session.caloriesBurned.round()} kcal',
                color: sc.calories,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSourceBadge(SiqueColors sc) {
    final lower = session.source.toLowerCase();
    if (session.isHevy || lower.contains('hevy')) {
      return SiqueBadge(
        label: 'Hevy',
        color: sc.trendWeight,
        icon: Icons.fitness_center_rounded,
      );
    }
    if (lower.contains('strava')) {
      return SiqueBadge(
        label: 'Strava',
        color: sc.calories,
        icon: Icons.directions_run_rounded,
      );
    }
    if (session.isHealthConnect ||
        lower.contains('health_connect') ||
        lower.contains('health connect')) {
      return SiqueBadge(
        label: 'Health Connect',
        color: sc.carbs,
        icon: Icons.sync_rounded,
      );
    }
    final displaySource = session.source.isEmpty ? 'Workout' : session.source;
    return SiqueBadge(
      label: displaySource,
      color: sc.textSecondary,
    );
  }

  Widget _buildMetricChip({
    required SiqueColors sc,
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: sc.textPrimary,
          ),
        ),
      ],
    );
  }
}
