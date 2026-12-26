import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/services/health_connect_sync_adapter.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sliding_segment.dart';

/// Dedicated settings and diagnostics screen for Health Connect synchronization.
class HealthSyncSettingsScreen extends ConsumerStatefulWidget {
  const HealthSyncSettingsScreen({super.key});

  @override
  ConsumerState<HealthSyncSettingsScreen> createState() =>
      _HealthSyncSettingsScreenState();
}

class _HealthSyncSettingsScreenState
    extends ConsumerState<HealthSyncSettingsScreen> {
  int _selectedDays = 30;

  @override
  void initState() {
    super.initState();
    final saved = ref
        .read(databaseProvider)
        .getSetting('hc_trailing_days', '30');
    _selectedDays = int.tryParse(saved) == 90 ? 90 : 30;
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(healthConnectSyncProvider);

    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        title: const Text('Health Connect Sync'),
        leading: IconButton(
          key: const Key('health_sync_back_btn'),
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                _buildStatusCard(sync),
                const SizedBox(height: 14),
                _buildSyncActionCard(sync),
                const SizedBox(height: 14),
                _buildChannelsCard(sync),
                const SizedBox(height: 14),
                _buildPrivacyCard(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(HealthSyncState st) {
    final connected = st.isAvailable && st.hasPermissions;
    final color = !st.isAvailable
        ? context.sc.textMuted
        : (connected ? context.sc.success : context.sc.warning);
    final label = !st.isAvailable
        ? 'Not Available'
        : (connected ? 'Connected' : 'Action Required');

    return Semantics(
      liveRegion: true,
      label: 'Health Connect Status: $label',
      child: Container(
        key: const Key('health_sync_status_card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.sc.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.sc.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.favorite_rounded, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Google Health Connect',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                        ),
                      ),
                      Text(
                        st.isAvailable
                            ? 'On-device health sync'
                            : 'Not available on device',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.sc.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!connected)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
              ],
            ),
            if (st.isAvailable && !st.hasPermissions) ...[
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref
                    .read(healthConnectSyncProvider.notifier)
                    .requestPermissions(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.sc.buttonBackground,
                  foregroundColor: context.sc.buttonText,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Grant Read Permissions',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSyncActionCard(HealthSyncState st) {
    return Container(
      key: const Key('health_sync_manual_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Synchronization',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Last: ${st.formattedLastSync}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.sc.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Syncs the past $_selectedDays days of weights and steps on device.',
            style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
          ),
          const SizedBox(height: 12),
          SiqueSlidingSegment<int>(
            options: const [
              SiqueSegmentOption<int>(value: 30, label: '30 Days'),
              SiqueSegmentOption<int>(value: 90, label: '90 Days'),
            ],
            selected: _selectedDays,
            onChanged: (next) {
              final changed = next != _selectedDays;
              ref
                  .read(databaseProvider)
                  .setSetting('hc_trailing_days', next.toString());
              ref.read(cloudSyncStateProvider.notifier).syncRootState();
              setState(() => _selectedDays = next);
              if (changed && st.isAvailable && st.hasPermissions) {
                unawaited(
                  ref
                      .read(healthConnectSyncProvider.notifier)
                      .syncNow(trailingDays: next),
                );
              } else if (next > 30) {
                final adapter = ref.read(healthSyncAdapterProvider);
                if (adapter is HealthConnectSyncAdapter) {
                  unawaited(adapter.requestHistoryPermission());
                }
              }
            },
          ),
          if (st.isAvailable && st.hasPermissions) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('health_sync_now_btn'),
                onPressed: st.isSyncing
                    ? null
                    : () => ref
                          .read(healthConnectSyncProvider.notifier)
                          .syncNow(trailingDays: _selectedDays),
                icon: st.isSyncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded, size: 16),
                label: Text(st.isSyncing ? 'Syncing...' : 'Sync Now'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.sc.buttonBackground,
                  foregroundColor: context.sc.buttonText,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
          if (st.isError && st.errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('health_sync_settings_error_recovery_card'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.sc.errorText.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: context.sc.errorText.withValues(alpha: 0.35),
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
                        color: context.sc.errorText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          st.errorMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.sc.errorText,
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
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: st.isSyncing
                              ? null
                              : () => ref
                                    .read(healthConnectSyncProvider.notifier)
                                    .syncNow(trailingDays: _selectedDays),
                          icon: const Icon(Icons.refresh_rounded, size: 14),
                          label: const Text('Retry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.sc.buttonBackground,
                            foregroundColor: context.sc.buttonText,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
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
          const SizedBox(height: 14),
          Container(
            key: const Key('health_sync_auto_status'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.sc.cardElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.sc.cardBorder),
            ),
            child: Row(
              children: [
                Icon(
                  st.isSyncing ? Icons.sync_rounded : Icons.autorenew_rounded,
                  size: 16,
                  color: context.sc.activeBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    st.isSyncing
                        ? 'Syncing past $_selectedDays days...'
                        : 'Auto-syncs on app open (last $_selectedDays days).',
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

  Widget _buildChannelsCard(HealthSyncState sync) {
    Widget row(IconData icon, String title, String sub) => Row(
      children: [
        Icon(icon, color: context.sc.activeBlue, size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.sc.textPrimary,
                ),
              ),
              Text(
                sub,
                style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Supported Channels',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          row(
            Icons.monitor_weight_rounded,
            'Scale Body Weight',
            'Smart scale daily logs feed trend weight',
          ),
          Divider(height: 16, color: context.sc.cardBorder),
          row(
            Icons.directions_walk_rounded,
            'Daily Steps',
            'Reads daily step counts and step sources',
          ),
          Divider(height: 16, color: context.sc.cardBorder),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Two-Way Nutrition Write-Back',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.sc.textPrimary,
                      ),
                    ),
                    Text(
                      'Log daily macros back to Health Connect.',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: sync.writeNutritionEnabled,
                onChanged: (val) {
                  AppHaptics.selectionClick();
                  ref
                      .read(healthConnectSyncProvider.notifier)
                      .setNutritionWriteBack(val);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, size: 18, color: context.sc.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Health data is synced privately on-device for your signed-in Sique account.',
              style: TextStyle(
                fontSize: 11,
                color: context.sc.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
