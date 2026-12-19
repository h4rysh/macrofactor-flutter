import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/providers/health_sync_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Section 6: Health Connect Sync Card with telemetry, last-synced time,
/// and "Sync Now" button (Key('profile_sync_now_btn')).
class HealthConnectSyncCard extends ConsumerWidget {
  const HealthConnectSyncCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthState = ref.watch(healthConnectSyncProvider);
    final isSyncing = healthState.isSyncing;

    return SiqueTonalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: context.sc.activeBlueText,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Google Health Connect',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(context, healthState),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Last Synced',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.sc.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      healthState.formattedLastSync,
                      key: const Key('profile_last_sync_text'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (healthState.syncedWorkoutsCount > 0 ||
                  healthState.syncedWeightsCount > 0) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Synced Records',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.sc.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${healthState.syncedWorkoutsCount} workouts, ${healthState.syncedWeightsCount} weights',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (healthState.isError && healthState.errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('health_sync_error_recovery_card'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.sc.calories.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color: context.sc.calories.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: context.sc.calories,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          healthState.errorMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.sc.calories,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('health_sync_error_permissions_btn'),
                          onPressed: () => ref
                              .read(healthConnectSyncProvider.notifier)
                              .requestPermissions(),
                          icon: const Icon(Icons.security_rounded, size: 14),
                          label: const Text('Permissions'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.sc.textPrimary,
                            side: BorderSide(color: context.sc.cardBorder),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('health_sync_error_retry_btn'),
                          onPressed: isSyncing
                              ? null
                              : () => ref
                                  .read(healthConnectSyncProvider.notifier)
                                  .syncNow(),
                          icon: const Icon(Icons.refresh_rounded, size: 14),
                          label: const Text('Retry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.sc.activeBlue,
                            foregroundColor:
                                Theme.of(context).colorScheme.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
              border: Border.all(color: context.sc.cardBorder),
            ),
            child: Row(
              children: [
                Icon(
                  isSyncing ? Icons.sync_rounded : Icons.autorenew_rounded,
                  size: 16,
                  color: context.sc.activeBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isSyncing
                        ? 'Syncing workouts & weights automatically...'
                        : healthState.syncedWorkoutsCount == 0
                            ? 'Auto-syncs on open. Using Google Fit? Enable "Sync Fit with Health Connect" in Fit Settings.'
                            : 'Workouts & weights sync automatically on open.',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.sc.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, HealthSyncState state) {
    if (state.isSyncing) {
      return SiqueBadge(
        label: 'Syncing',
        color: context.sc.activeBlue,
      );
    }
    if (state.isSuccess) {
      return SiqueBadge(
        label: 'Active',
        color: context.sc.success,
        icon: Icons.check_circle_rounded,
      );
    }
    if (state.isError) {
      return SiqueBadge(
        label: 'Sync Error',
        color: context.sc.calories,
        icon: Icons.error_outline_rounded,
      );
    }
    return SiqueBadge(
      label: 'Idle',
      color: context.sc.textSecondary,
    );
  }
}
