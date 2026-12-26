import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/constants/app_metadata.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/about_screen.dart';
import 'package:sique/presentation/screens/account_profile_screen.dart';
import 'package:sique/presentation/screens/expenditure_settings_screen.dart';
import 'package:sique/presentation/screens/food_log_settings_screen.dart';
import 'package:sique/presentation/screens/notifications_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';
import 'package:sique/presentation/widgets/profile_avatar_button.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sliding_segment.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/sique_theme_wipe.dart';

/// Hub screen for the "More" bottom navigation destination.
/// Grouped into Apple Health inset cards:
/// 1. Account & Profile
/// 2. Coaching & Logging
/// 3. Data & Integrations
/// 4. Data Management & Legal
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  Offset? _themeToggleOrigin;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final useLbs = ref.watch(useImperialUnitsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final hapticsEnabled = ref.watch(hapticsEnabledProvider);
    final soundEffectsEnabled = ref.watch(soundEffectsEnabledProvider);
    final notifPrefs = ref.watch(notificationPreferencesProvider);
    final sc = context.sc;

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
              // 1. ACCOUNT
              _buildSectionHeader(context, 'Account'),
              _buildInsetGroup(
                context: context,
                children: [
                  _buildAccountRow(context, user),
                ],
              ),

              const SizedBox(height: 20),

              // 2. COACHING & LOGGING
              _buildSectionHeader(context, 'Coaching & Logging'),
              _buildInsetGroup(
                context: context,
                children: [
                  _buildSettingsRow(
                    context: context,
                    icon: Icons.restaurant_outlined,
                    title: 'Food Log Settings',
                    subtitle: 'Units, oil defaults & timeline',
                    destination: const FoodLogSettingsScreen(),
                  ),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildSettingsRow(
                    context: context,
                    icon: Icons.monitor_weight_outlined,
                    title: 'Expenditure Settings',
                    subtitle: 'Starting burn, adaptation pace & steps',
                    destination: const ExpenditureSettingsScreen(),
                  ),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildSettingsRow(
                    context: context,
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifications',
                    subtitle: notifPrefs.enabled
                        ? '${notifPrefs.activeCount} active'
                        : 'Off',
                    destination: const NotificationsScreen(),
                  ),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildUnitsRow(context, ref, useLbs),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildAppearanceRow(context, ref, themeMode),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildHapticsRow(context, ref, hapticsEnabled),
                  if (AppSounds.isSupported) ...[
                    Divider(
                      height: 1,
                      indent: 52,
                      color: sc.cardBorder,
                    ),
                    _buildSoundEffectsRow(context, ref, soundEffectsEnabled),
                  ],
                ],
              ),

              const SizedBox(height: 20),

              // 3. ABOUT & LEGAL
              _buildSectionHeader(context, 'About & Legal'),
              _buildInsetGroup(
                context: context,
                children: [
                  _buildSettingsRow(
                    context: context,
                    icon: Icons.info_outline_rounded,
                    title: 'About Sique',
                    subtitle: AppMetadata.versionBadge,
                    destination: const AboutScreen(),
                  ),
                  Divider(
                    height: 1,
                    indent: 52,
                    color: sc.cardBorder,
                  ),
                  _buildAttributionAndLegalRow(context),
                ],
              ),
              SizedBox(height: 100 + MediaQuery.paddingOf(context).bottom),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInsetGroup({
    required BuildContext context,
    required List<Widget> children,
  }) {
    return SiqueTonalCard(
      padding: EdgeInsets.zero,
      borderRadius: AppRadii.lgBorderRadius,
      child: ClipRRect(
        borderRadius: AppRadii.lgBorderRadius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildUnitsRow(BuildContext context, WidgetRef ref, bool useLbs) {
    final sc = context.sc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.straighten_rounded, color: sc.accent, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Display Units',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  useLbs ? 'Imperial (lbs, ft/in)' : 'Metric (kg, cm)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
              child: SiqueSlidingSegment<bool>(
                compact: true,
                height: 36,
                options: const [
                  SiqueSegmentOption<bool>(value: false, label: 'kg'),
                  SiqueSegmentOption<bool>(value: true, label: 'lbs'),
                ],
                selected: useLbs,
                onChanged: (next) {
                  ref.read(useImperialUnitsProvider.notifier).setImperial(next);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceRow(
    BuildContext context,
    WidgetRef ref,
    ThemeMode themeMode,
  ) {
    final sc = context.sc;
    final modeLabel = switch (themeMode) {
      ThemeMode.system => 'System (Auto)',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.palette_outlined, color: sc.accent, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: sc.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      modeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sc.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Listener(
            onPointerDown: (event) => _themeToggleOrigin = event.position,
            child: SiqueSlidingSegment<ThemeMode>(
              key: const Key('more_appearance_segmented'),
              options: const [
                SiqueSegmentOption<ThemeMode>(
                  value: ThemeMode.system,
                  label: 'System',
                ),
                SiqueSegmentOption<ThemeMode>(
                  value: ThemeMode.light,
                  label: 'Light',
                ),
                SiqueSegmentOption<ThemeMode>(
                  value: ThemeMode.dark,
                  label: 'Dark',
                ),
              ],
              selected: themeMode,
              enableSound: false,
              onChanged: (next) {
                final origin = _themeToggleOrigin;
                _themeToggleOrigin = null;
                AppSounds.themeWipe();
                final wipeHost = SiqueThemeWipeHost.maybeOf(context);
                if (wipeHost != null) {
                  wipeHost.triggerWipe(
                    origin: origin,
                    onSwitchTheme: () =>
                        ref.read(themeModeProvider.notifier).setThemeMode(next),
                  );
                } else {
                  ref.read(themeModeProvider.notifier).setThemeMode(next);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHapticsRow(
    BuildContext context,
    WidgetRef ref,
    bool hapticsEnabled,
  ) {
    final sc = context.sc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            Icons.vibration_rounded,
            color: sc.accent,
            size: 22,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Haptic Feedback',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hapticsEnabled ? 'Tactile feedback on interactions' : 'Off',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: sc.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            key: const Key('more_haptics_switch'),
            value: hapticsEnabled,
            onChanged: (next) {
              ref.read(hapticsEnabledProvider.notifier).setEnabled(next);
              if (next) {
                AppHaptics.selectionClick();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSoundEffectsRow(
    BuildContext context,
    WidgetRef ref,
    bool soundEnabled,
  ) {
    final sc = context.sc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            soundEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
            color: sc.accent,
            size: 22,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sound Effects',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  soundEnabled ? 'Auto-muted in silent mode' : 'Off',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: sc.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            key: const Key('more_sound_effects_switch'),
            value: soundEnabled,
            onChanged: (next) {
              ref.read(soundEffectsEnabledProvider.notifier).setEnabled(next);
              if (next) {
                AppFeedback.playPair(
                  haptic: SiqueHaptic.selection,
                  sound: SiqueSound.tick,
                );
              } else {
                AppHaptics.selectionClick();
              }
            },
          ),
        ],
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
          fontWeight: FontWeight.w600,
          color: context.sc.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildAttributionAndLegalRow(BuildContext context) {
    final sc = context.sc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.restaurant_menu_rounded, size: 20, color: sc.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Nutrition data: ICMR-NIN IFCT 2017.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              TextButton(
                key: const Key('more_medical_disclaimer_btn'),
                onPressed: () => AuthLegalFooter.showMedicalDisclaimer(context),
                child: Text(
                  'Medical Disclaimer',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sc.activeBlueText,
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
                    color: sc.activeBlueText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccountRow(BuildContext context, UserAccount? user) {
    final sc = context.sc;
    final isSignedIn = user != null && user.isAuthenticated;
    final displayName = isSignedIn && user.displayName.trim().isNotEmpty
        ? user.displayName.trim()
        : 'Sique Athlete';
    final subtitle = isSignedIn && user.email.trim().isNotEmpty
        ? user.email.trim()
        : 'Sign in with Google to sync data';

    return Semantics(
      button: true,
      hint: 'Opens account profile',
      child: SiqueBouncy(
        key: const Key('more_account_card'),
        scaleDown: 0.985,
        haptic: SiqueHaptic.light,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AccountProfileScreen(),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              ProfileAvatarButton(
                user: user,
                size: 44,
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
                      ],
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
                size: 14,
                color: sc.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsRow({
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
        scaleDown: 0.985,
        haptic: SiqueHaptic.light,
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
              Icon(
                icon,
                color: sc.accent,
                size: 22,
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
