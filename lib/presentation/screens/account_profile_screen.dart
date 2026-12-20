import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/providers/health_sync_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/google_account_card.dart';
import 'package:sique/presentation/widgets/health_connect_sync_card.dart';
import 'package:sique/presentation/widgets/physical_stats_summary_card.dart';
import 'package:sique/presentation/widgets/recent_workout_card.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/workout_consistency_tracker.dart';
import 'package:sique/presentation/widgets/workout_stats_hero_grid.dart';

/// Complete Account & Workout Training Profile Screen.
/// Composes 6 modular widgets into an Apple Obsidian Dark scroll view.
class AccountProfileScreen extends ConsumerWidget {
  const AccountProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    // Listen for transient auth errors to show feedback
    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (next is AuthError &&
          (previous is! AuthError || previous.message != next.message)) {
        AppHaptics.warningFeedback();
        showSiqueSnackBar(
          context,
          next.message,
          backgroundColor: sc.cardElevated,
        );
      }
    });

    // Listen for health sync error feedback
    ref.listen<HealthSyncState>(healthConnectSyncProvider, (previous, next) {
      final msg = next.errorMessage;
      if (next.isError &&
          msg != null &&
          (previous?.isError != true || previous?.errorMessage != msg)) {
        AppHaptics.warningFeedback();
        showSiqueSnackBar(
          context,
          msg,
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: const [
                GoogleAccountCard(),
                SizedBox(height: 16),
                WorkoutStatsHeroGrid(),
                SizedBox(height: 16),
                WorkoutConsistencyTracker(),
                SizedBox(height: 16),
                RecentWorkoutsFeed(),
                SizedBox(height: 16),
                PhysicalStatsSummaryCard(),
                SizedBox(height: 16),
                HealthConnectSyncCard(),
                SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
