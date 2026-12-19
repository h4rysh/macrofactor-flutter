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
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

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
              _buildAvatar(context, user),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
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
                        style: TextStyle(
                          fontSize: 12,
                          color: context.sc.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _buildAuthProviderBadge(context, user),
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
                color: context.sc.calories.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color: context.sc.calories.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: context.sc.calories,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Google Sign-In Alert',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.sc.calories,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss error',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: context.sc.calories,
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
                    style: TextStyle(
                      fontSize: 11,
                      color: context.sc.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          _buildAuthButton(context, ref, user, isLoading),
          if (user.isAuthenticated) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(color: context.sc.cardBorder, height: 1),
            ),
            _buildCloudSyncRow(context, ref),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: context.sc.cardBorder, height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Health Connect Sync',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.sc.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Auto-sync workouts & smart scale weights directly from device',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.sc.textSecondary,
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
                activeTrackColor: context.sc.activeBlue,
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

  Widget _buildAvatar(BuildContext context, UserAccount user) {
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
                  errorBuilder: (_, __, ___) =>
                      _buildFallbackInitial(context, user),
                ),
              )
            : _buildFallbackInitial(context, user),
      ),
    );
  }

  Widget _buildFallbackInitial(BuildContext context, UserAccount user) {
    final initial = user.displayName.trim().isNotEmpty
        ? user.displayName.trim().characters.first.toUpperCase()
        : 'G';
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [
          context.sc.activeBlue.withValues(alpha: 0.8),
          context.sc.expenditure.withValues(alpha: 0.8),
        ]),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.onPrimary,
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
                    final confirm = await showSiqueDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: context.sc.cardSurface,
                        title: Text('Sign Out',
                            style: TextStyle(color: context.sc.textPrimary)),
                        content: Text(
                          'Signing out clears the local cache on this device. Your Sique cloud data remains safely backed up in Firebase and will restore automatically when you sign back in.',
                          style: TextStyle(color: context.sc.textSecondary),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text('Sign Out',
                                style: TextStyle(color: context.sc.calories)),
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
                color: context.sc.calories.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                    color: context.sc.calories.withValues(alpha: 0.4),
                    width: 1),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.sc.calories,
                      ),
                    )
                  else ...[
                    Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: context.sc.calories,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Sign Out',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.sc.calories,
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
              child: Text(
                'Delete Account',
                style: TextStyle(
                  fontSize: 12,
                  color: context.sc.textSecondary,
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
              color: context.sc.warning.withValues(alpha: 0.12),
              borderRadius: AppRadii.mdBorderRadius,
              border: Border.all(
                color: context.sc.warning.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    color: context.sc.warning, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sign-in unavailable: Firebase not configured',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.sc.warning,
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
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                        content: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: context.sc.warning,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Sign-in unavailable: Firebase not configured',
                              ),
                            ),
                          ],
                        ),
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
              color: isConfigured
                  ? context.sc.activeBlue
                  : context.sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
              border: isConfigured
                  ? null
                  : Border.all(color: context.sc.cardBorder, width: 1),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  )
                else ...[
                  Icon(Icons.login_rounded,
                      size: 18,
                      color: isConfigured
                          ? Theme.of(context).colorScheme.onPrimary
                          : context.sc.textSecondary),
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
                            ? Theme.of(context).colorScheme.onPrimary
                            : context.sc.textSecondary,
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

  Widget _buildCloudSyncRow(BuildContext context, WidgetRef ref) {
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
      CloudSyncStatus.idle => context.sc.textSecondary,
      CloudSyncStatus.syncing => context.sc.activeBlue,
      CloudSyncStatus.synced => context.sc.protein,
      CloudSyncStatus.offline => context.sc.warning,
      CloudSyncStatus.error => context.sc.calories,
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
                  Flexible(
                    child: Text(
                      'Cloud Sync',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.sc.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      statusLabel,
                      key: const Key('cloud_sync_status_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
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
                style: TextStyle(
                  fontSize: 11,
                  color: context.sc.textSecondary,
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

  Widget _buildAuthProviderBadge(BuildContext context, UserAccount user) {
    if (!user.isAuthenticated || user.authProvider == AuthProviderType.guest) {
      return SiqueBadge(
        key: const Key('profile_auth_provider_badge'),
        label: 'Guest Mode',
        color: context.sc.warning,
        icon: Icons.cloud_off_rounded,
      );
    }
    return SiqueBadge(
      key: const Key('profile_auth_provider_badge'),
      label: 'Google Account',
      color: context.sc.activeBlue,
      icon: Icons.g_mobiledata_rounded,
    );
  }
}
