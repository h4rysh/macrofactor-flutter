import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/auth/delete_account_dialog.dart';
import 'package:sique/presentation/screens/data_export_screen.dart';
import 'package:sique/presentation/screens/health_sync_settings_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/google_account_card.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

/// Unified Account, Sync, Export & Data Hub.
class AccountProfileScreen extends ConsumerWidget {
  const AccountProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final user = ref.watch(currentUserProvider);

    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (next is AuthError &&
          (previous is! AuthError || previous.message != next.message)) {
        AppFeedback.playPair(
          haptic: SiqueHaptic.warning,
          sound: SiqueSound.errorKnock,
        );
        showSiqueSnackBar(
          context,
          next.message,
          backgroundColor: sc.cardElevated,
        );
      }
    });

    return Scaffold(
      backgroundColor: sc.background,
      appBar: AppBar(
        title: const Text('Account & Profile'),
        leading: IconButton(
          key: const Key('profile_back_btn'),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              children: [
                const GoogleAccountCard(),
                const SizedBox(height: 22),
                _buildSectionHeader(context, 'Sync & Data'),
                _buildInsetGroup(
                  context: context,
                  children: [
                    _buildNavRow(
                      context: context,
                      key: const Key('profile_health_connect_row'),
                      icon: Icons.sync_rounded,
                      title: 'Health Connect Sync',
                      subtitle: 'Weights, steps & nutrition',
                      destination: const HealthSyncSettingsScreen(),
                    ),
                    Divider(
                      height: 1,
                      indent: 52,
                      color: sc.cardBorder,
                    ),
                    _buildNavRow(
                      context: context,
                      key: const Key('profile_data_export_row'),
                      icon: Icons.download_rounded,
                      title: 'Data Export & Diagnostics',
                      subtitle: 'JSON, CSV & encrypted backups',
                      destination: const DataExportScreen(),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _buildSectionHeader(context, 'Danger Zone'),
                _buildDeleteDataTile(context, user),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8, top: 2),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: context.sc.textMuted,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  Widget _buildInsetGroup({
    required BuildContext context,
    required List<Widget> children,
  }) {
    final sc = context.sc;
    return Container(
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  Widget _buildNavRow({
    required BuildContext context,
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget destination,
  }) {
    final sc = context.sc;
    return Semantics(
      button: true,
      hint: 'Navigates to $title screen',
      child: InkWell(
        key: key,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => destination,
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Icon(icon, color: sc.accent, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: sc.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: sc.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteDataTile(BuildContext context, UserAccount? user) {
    final sc = context.sc;
    final resolvedUser = user ?? UserAccount.guest;
    return SiqueBouncy(
      key: const Key('profile_delete_account_btn'),
      onTap: () => DeleteAccountDialog.show(context, user: resolvedUser),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: sc.errorText.withValues(alpha: 0.08),
          borderRadius: AppRadii.lgBorderRadius,
          border: Border.all(
            color: sc.errorText.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: sc.errorText, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    resolvedUser.isAuthenticated
                        ? 'Delete Account & Data'
                        : 'Delete All My Data',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: sc.errorText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    resolvedUser.isAuthenticated
                        ? 'Permanently delete cloud and device data'
                        : 'Wipe local data and reset account',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: sc.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: sc.errorText,
            ),
          ],
        ),
      ),
    );
  }
}
