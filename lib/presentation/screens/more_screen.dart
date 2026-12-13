import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/about_screen.dart';
import 'package:sique/presentation/screens/account_profile_screen.dart';
import 'package:sique/presentation/screens/auth/delete_account_dialog.dart';
import 'package:sique/presentation/screens/data_export_screen.dart';
import 'package:sique/presentation/screens/expenditure_settings_screen.dart';
import 'package:sique/presentation/screens/food_log_settings_screen.dart';
import 'package:sique/presentation/screens/health_sync_settings_screen.dart';
import 'package:sique/presentation/screens/profile_targets_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';
import 'package:sique/presentation/widgets/profile_avatar_button.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Hub screen for the "More" bottom navigation destination.
/// Grouped into 4 obsidian cards:
/// 1. ACCOUNT & PROFILE
/// 2. COACHING & LOGGING
/// 3. DATA & INTEGRATIONS
/// 4. LEGAL & DANGER ZONE
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final profile = ref.watch(userProfileProvider);
    final targets = ref.watch(macroTargetProvider);
    final useLbs = ref.watch(useImperialUnitsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final sc = context.sc;

    final weightDisplay = UnitFormatter.formatWeight(
      profile.currentWeightKg,
      useLbs: useLbs,
    );
    final profileSummary =
        '$weightDisplay · ${targets.targetCalories.round()} kcal/day';

    return Scaffold(
      backgroundColor: sc.background,
      appBar: AppBar(
        title: const Text('More'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // 1. ACCOUNT & PROFILE
              _buildSectionHeader(context, 'Account & Profile'),
              _buildAccountCard(context, user),
              const SizedBox(height: 8),
              _buildSettingsTile(
                context: context,
                icon: Icons.account_circle_outlined,
                title: 'Profile & Targets',
                subtitle: profileSummary,
                destination: const ProfileTargetsScreen(),
              ),

              const SizedBox(height: 16),

              // 2. COACHING & LOGGING
              _buildSectionHeader(context, 'Coaching & Logging'),
              _buildSettingsTile(
                context: context,
                icon: Icons.restaurant_outlined,
                title: 'Food Log Settings',
                subtitle:
                    'Timeline display, portion units, cooking oil modifiers',
                destination: const FoodLogSettingsScreen(),
              ),
              _buildSettingsTile(
                context: context,
                icon: Icons.monitor_weight_outlined,
                title: 'Expenditure & Weight Settings',
                subtitle: 'Adaptation speed & weight trend smoothing',
                destination: const ExpenditureSettingsScreen(),
              ),
              _buildUnitsTile(context, ref, useLbs),
              _buildAppearanceTile(context, ref, themeMode),

              const SizedBox(height: 16),

              // 3. DATA & INTEGRATIONS
              _buildSectionHeader(context, 'Data & Integrations'),
              _buildSettingsTile(
                context: context,
                icon: Icons.sync_rounded,
                title: 'Health Connect Sync',
                subtitle:
                    'Scale weight, workout sessions, permission diagnostics',
                destination: const HealthSyncSettingsScreen(),
              ),
              _buildSettingsTile(
                context: context,
                icon: Icons.download_rounded,
                title: 'Data Export & Diagnostics',
                subtitle: 'Export logs to JSON or CSV, inspect database health',
                destination: const DataExportScreen(),
              ),

              const SizedBox(height: 16),

              // 4. DATA MANAGEMENT & LEGAL
              _buildSectionHeader(context, 'Data Management & Legal'),
              _buildSettingsTile(
                context: context,
                icon: Icons.info_outline_rounded,
                title: 'About Sique',
                subtitle: 'v4.2.0 • Clean-Room Adherence-Neutral',
                destination: const AboutScreen(),
              ),
              _buildAttributionAndLegalCard(context),
              const SizedBox(height: 10),
              _buildDeleteDataTile(context, user),
              const SizedBox(height: 110),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnitsTile(BuildContext context, WidgetRef ref, bool useLbs) {
    final sc = context.sc;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: sc.cardBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Icon(Icons.straighten_rounded, color: sc.activeBlue, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Display Units',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  useLbs ? 'Imperial (lbs, ft/in)' : 'Metric (kg, cm)',
                  style: TextStyle(fontSize: 12, color: sc.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(value: false, label: Text('kg')),
                  ButtonSegment<bool>(value: true, label: Text('lbs')),
                ],
                selected: {useLbs},
                onSelectionChanged: (sel) {
                  AppHaptics.selectionClick();
                  ref
                      .read(useImperialUnitsProvider.notifier)
                      .setImperial(sel.first);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceTile(
    BuildContext context,
    WidgetRef ref,
    ThemeMode themeMode,
  ) {
    final sc = context.sc;
    final modeLabel = switch (themeMode) {
      ThemeMode.system => 'System (Auto)',
      ThemeMode.light => 'Pure Paper Light',
      ThemeMode.dark => 'Obsidian Dark',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: sc.cardBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Icon(Icons.palette_outlined, color: sc.activeBlue, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appearance',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  modeLabel,
                  style: TextStyle(fontSize: 12, color: sc.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: SegmentedButton<ThemeMode>(
                key: const Key('more_appearance_segmented'),
                segments: const [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    label: Text('System'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    label: Text('Light'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                  ),
                ],
                selected: {themeMode},
                onSelectionChanged: (sel) {
                  AppHaptics.selectionClick();
                  ref.read(themeModeProvider.notifier).setThemeMode(sel.first);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: context.sc.textSecondary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildAttributionAndLegalCard(BuildContext context) {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.restaurant_menu_rounded,
                  size: 16, color: sc.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Nutritional data sourced from ICMR-NIN IFCT 2017 (Indian Food Composition Tables).',
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: sc.cardBorder),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(
                key: const Key('more_medical_disclaimer_btn'),
                onPressed: () => AuthLegalFooter.showMedicalDisclaimer(context),
                child: Text(
                  'Medical Disclaimer',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sc.activeBlue,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              Text('•', style: TextStyle(color: sc.textMuted)),
              TextButton(
                key: const Key('more_privacy_policy_btn'),
                onPressed: () => AuthLegalFooter.showPrivacyPolicy(context),
                child: Text(
                  'Privacy Policy',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sc.activeBlue,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteDataTile(BuildContext context, UserAccount? user) {
    final sc = context.sc;
    return SiqueBouncy(
      key: const Key('more_delete_data_tile'),
      onTap: () {
        DeleteAccountDialog.show(
          context,
          user: user ?? UserAccount.guest,
        );
      },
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
                    'Delete All My Data',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: sc.errorText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Permanently wipe local databases and reset account',
                    style: TextStyle(
                      fontSize: 12,
                      color: sc.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: sc.errorText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountCard(BuildContext context, UserAccount? user) {
    final sc = context.sc;
    final isSignedIn = user != null && user.isAuthenticated;
    final displayName = isSignedIn && user.displayName.trim().isNotEmpty
        ? user.displayName.trim()
        : 'Sique Athlete';
    final subtitle = isSignedIn && user.email.trim().isNotEmpty
        ? user.email.trim()
        : 'Sign in with Google to sync workouts & scale data';

    return SiqueBouncy(
      key: const Key('more_account_card'),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AccountProfileScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: sc.cardSurface,
          borderRadius: AppRadii.lgBorderRadius,
          border: Border.all(color: sc.cardBorder),
        ),
        child: Row(
          children: [
            ProfileAvatarButton(
              user: user,
              size: 46,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: sc.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isSignedIn && user.healthConnectEnabled) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: sc.activeBlue.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'SYNC ACTIVE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: sc.activeBlue,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: sc.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: sc.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget destination,
  }) {
    final sc = context.sc;
    return Semantics(
      button: true,
      hint: 'Navigates to $title screen',
      child: SiqueBouncy(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => destination,
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: sc.cardSurface,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(color: sc.cardBorder),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: sc.cardElevated,
                  borderRadius: AppRadii.mdBorderRadius,
                ),
                child: Icon(
                  icon,
                  color: sc.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: sc.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
