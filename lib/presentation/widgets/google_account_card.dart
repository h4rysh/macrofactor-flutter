import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/screens/auth/delete_account_dialog.dart';
import 'package:sique/presentation/screens/onboarding/welcome_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Section 1: Google Account Card displaying user info and auth controls.
class GoogleAccountCard extends ConsumerWidget {
  const GoogleAccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final user = authState.user;
    final isLoading = authState is AuthLoading;

    return SiqueTonalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildAvatar(user),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      readOnly: true,
                      label:
                          'Account email: ${user.email.isNotEmpty ? user.email : "Not signed in"}',
                      child: Text(
                        user.email.isNotEmpty ? user.email : 'Not signed in',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _buildAuthProviderBadge(user),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (authState is AuthError) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.calories.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color: AppTheme.calories.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.calories,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Google Sign-In Alert',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.calories,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss error',
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: AppTheme.calories,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => ref
                            .read(authNotifierProvider.notifier)
                            .clearError(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    authState.message,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          _buildAuthButton(context, ref, user, isLoading),
          if (user.isAuthenticated) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(color: AppTheme.cardBorder, height: 1),
            ),
            _buildCloudSyncRow(ref),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: AppTheme.cardBorder, height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Health Connect Sync',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Auto-sync workouts & smart scale weights directly from device',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                key: const Key('profile_health_connect_toggle'),
                value: user.healthConnectEnabled,
                activeTrackColor: AppTheme.activeBlue,
                onChanged: (val) => ref
                    .read(authNotifierProvider.notifier)
                    .setHealthConnectEnabled(val),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _isSafePhotoUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    final uri = Uri.tryParse(raw.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  Widget _buildAvatar(UserAccount user) {
    final photoUrl = user.photoUrl?.trim();
    return Semantics(
      label: 'Profile avatar',
      child: SizedBox(
        width: 52,
        height: 52,
        child: _isSafePhotoUrl(photoUrl)
            ? ClipOval(
                child: Image.network(
                  photoUrl!,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildFallbackInitial(user),
                ),
              )
            : _buildFallbackInitial(user),
      ),
    );
  }

  Widget _buildFallbackInitial(UserAccount user) {
    final initial = user.displayName.trim().isNotEmpty
        ? user.displayName.trim().characters.first.toUpperCase()
        : 'G';
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [
          AppTheme.activeBlue.withValues(alpha: 0.8),
          AppTheme.expenditure.withValues(alpha: 0.8),
        ]),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildAuthButton(
      BuildContext context, WidgetRef ref, UserAccount user, bool isLoading) {
    final authRepo = ref.watch(authRepositoryProvider);
    final isConfigured = authRepo.isConfigured;

    if (user.isAuthenticated) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SiqueBouncy(
            onTap: isLoading
                ? null
                : () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: AppTheme.cardSurface,
                        title: const Text('Sign Out',
                            style: TextStyle(color: AppTheme.textPrimary)),
                        content: const Text(
                          'Signing out clears the local cache on this device. Your Sique cloud data remains safely backed up in Firebase and will restore automatically when you sign back in.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Sign Out',
                                style: TextStyle(color: AppTheme.calories)),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      await ref.read(authNotifierProvider.notifier).signOut();
                      if (context.mounted) {
                        Navigator.of(context, rootNavigator: true)
                            .pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) => const WelcomeScreen(),
                          ),
                          (_) => false,
                        );
                      }
                    }
                  },
            child: Container(
              key: const Key('profile_sign_out_btn'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: AppTheme.calories.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                    color: AppTheme.calories.withValues(alpha: 0.4), width: 1),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.calories,
                      ),
                    )
                  else ...[
                    const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: AppTheme.calories,
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Sign Out',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.calories,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              key: const Key('profile_delete_account_btn'),
              onPressed: isLoading
                  ? null
                  : () => DeleteAccountDialog.show(context, user: user),
              child: const Text(
                'Delete Account',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (!isConfigured) ...[
          Container(
            key: const Key('firebase_unconfigured_banner'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.warning.withValues(alpha: 0.12),
              borderRadius: AppRadii.mdBorderRadius,
              border: Border.all(
                color: AppTheme.warning.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    color: AppTheme.warning, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sign-in unavailable: Firebase not configured',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SiqueBouncy(
          onTap: isLoading
              ? null
              : () {
                  if (!isConfigured) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Sign-in unavailable: Firebase not configured'),
                        backgroundColor: AppTheme.warning,
                      ),
                    );
                    return;
                  }
                  ref.read(authNotifierProvider.notifier).signInWithGoogle();
                },
          child: Container(
            key: const Key('profile_sign_in_btn'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: isConfigured ? AppTheme.activeBlue : AppTheme.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
              border: isConfigured
                  ? null
                  : Border.all(color: AppTheme.cardBorder, width: 1),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else ...[
                  Icon(Icons.login_rounded,
                      size: 18,
                      color:
                          isConfigured ? Colors.white : AppTheme.textSecondary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Sign in with Google',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isConfigured
                            ? Colors.white
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCloudSyncRow(WidgetRef ref) {
    final syncState = ref.watch(cloudSyncStateProvider);
    final isSyncing = syncState.status == CloudSyncStatus.syncing;
    final statusLabel = switch (syncState.status) {
      CloudSyncStatus.idle => 'Idle',
      CloudSyncStatus.syncing => 'Syncing...',
      CloudSyncStatus.synced => 'Synced',
      CloudSyncStatus.offline => 'Offline',
      CloudSyncStatus.error => 'Sync Error',
    };
    final statusColor = switch (syncState.status) {
      CloudSyncStatus.idle => AppTheme.textSecondary,
      CloudSyncStatus.syncing => AppTheme.activeBlue,
      CloudSyncStatus.synced => AppTheme.protein,
      CloudSyncStatus.offline => AppTheme.warning,
      CloudSyncStatus.error => AppTheme.calories,
    };
    final lastSyncedText = syncState.lastSyncedAt != null
        ? 'Last synced ${DateFormat('MMM d, h:mm a').format(syncState.lastSyncedAt!)}'
        : 'Cloud backup active';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Cloud Sync',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    statusLabel,
                    key: const Key('cloud_sync_status_label'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                syncState.errorMessage != null &&
                        syncState.status == CloudSyncStatus.error
                    ? syncState.errorMessage!
                    : lastSyncedText,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          key: const Key('cloud_sync_now_btn'),
          onPressed: isSyncing
              ? null
              : () => ref.read(cloudSyncStateProvider.notifier).syncNow(),
          icon: isSyncing
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cloud_sync_rounded, size: 16),
          label: const Text('Sync Now'),
        ),
      ],
    );
  }

  Widget _buildAuthProviderBadge(UserAccount user) {
    if (!user.isAuthenticated || user.authProvider == AuthProviderType.guest) {
      return const SiqueBadge(
        key: Key('profile_auth_provider_badge'),
        label: 'Guest Mode',
        color: AppTheme.warning,
        icon: Icons.cloud_off_rounded,
      );
    }
    return const SiqueBadge(
      key: Key('profile_auth_provider_badge'),
      label: 'Google Account',
      color: AppTheme.activeBlue,
      icon: Icons.g_mobiledata_rounded,
    );
  }
}
