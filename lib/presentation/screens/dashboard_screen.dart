import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_primitives.dart';
import '../widgets/expenditure_card.dart';
import '../widgets/food/quick_add_macros_sheet.dart';
import '../widgets/macro_gauge_ring.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/strategy/metabolic_analytics_sheet.dart';
import '../widgets/weight_trend_card.dart';
import 'account_profile_screen.dart';
import 'food_search_screen.dart';
import 'weight_log_modal.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Authentic Sique Dashboard Screen (Insights & Analytics Hub).
/// Displays Focus Tile (Macro Gauge Ring), Adaptive Expenditure,
/// Smoothed Weight Trend V2, and Energy Balance cards.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    this.onNavigateToStrategy,
    this.onNavigateToFoodLog,
  });

  final VoidCallback? onNavigateToStrategy;
  final VoidCallback? onNavigateToFoodLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final now = ref.watch(clockProvider)();
    final selectedDateStr = ref.watch(selectedDateProvider);
    final selectedDate = DateTime.tryParse(selectedDateStr) ?? now;
    final selectedDateWithTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      now.hour,
      now.minute,
      now.second,
    );

    final dailyNutrition = ref.watch(dailyNutritionSummaryProvider);
    final macroTarget = ref.watch(dailyMacroTargetProvider);
    final expenditureState = ref.watch(expenditureStateProvider);
    final expenditureSeries = ref.watch(expenditureHistorySeriesProvider);
    final weightSeries = ref.watch(weightTrendSeriesProvider);
    final latestTrendPoint = ref.watch(latestTrendWeightProvider);
    final profile = ref.watch(userProfileProvider);
    final useLbs = ref.watch(useImperialUnitsProvider);
    final currentUser = ref.watch(currentUserProvider);
    final syncState = ref.watch(healthConnectSyncProvider);

    final energyBalanceKcal =
        (dailyNutrition.calories - expenditureState.expenditureKcal).round();

    return Scaffold(
      backgroundColor: sc.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: sc.activeBlue,
          backgroundColor: sc.cardElevated,
          onRefresh: () async {
            AppHaptics.lightImpact();
            final messenger = ScaffoldMessenger.of(context);
            await ref.read(healthConnectSyncProvider.notifier).syncNow();
            if (!context.mounted) return;
            final after = ref.read(healthConnectSyncProvider);
            if (after.errorMessage != null) {
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(after.errorMessage!),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 1. Sleek Dashboard Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    DateFormat('EEEE, MMM d')
                                        .format(selectedDate),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: sc.textSecondary,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: syncState.isSyncing
                                        ? 'Health Connect syncing'
                                        : (syncState.hasPermissions
                                            ? 'Health Connect synced'
                                            : 'Health Connect not connected'),
                                    child: Semantics(
                                      label: syncState.isSyncing
                                          ? 'Health Connect syncing'
                                          : (syncState.hasPermissions
                                              ? 'Health Connect synced'
                                              : 'Health Connect not connected'),
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: syncState.isSyncing
                                              ? sc.activeBlue
                                              : (syncState.hasPermissions
                                                  ? sc.expenditure
                                                  : sc.cardBorder),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Dashboard',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: sc.textPrimary,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: ProfileAvatarButton(
                            key: const Key('dashboard_profile_avatar_btn'),
                            user: currentUser,
                            size: 36,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const AccountProfileScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 2. Dashboard Body Cards
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(
                    [
                      // A. Nutrition Focus Tile: Macro Gauge Ring (Calories + P/F/C breakdown)
                      SiqueEntrance(
                        index: 0,
                        child: MacroGaugeRing(
                          consumed: dailyNutrition,
                          targets: macroTarget,
                        ),
                      ),
                      if ((macroTarget.calories > 0 &&
                              dailyNutrition.calories >=
                                  macroTarget.calories * 0.80) ||
                          (macroTarget.proteinGrams > 0 &&
                              dailyNutrition.protein >=
                                  macroTarget.proteinGrams * 0.80)) ...[
                        const SizedBox(height: 12),
                        SiqueEndOfDayWrapCard(
                          consumedCalories: dailyNutrition.calories,
                          targetCalories: macroTarget.calories,
                          consumedProtein: dailyNutrition.protein,
                          targetProtein: macroTarget.proteinGrams,
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Quick Action Strip
                      SiqueEntrance(
                        index: 1,
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildActionPill(
                                sc: sc,
                                icon: Icons.add_rounded,
                                label: 'Log Food',
                                isPrimary: true,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    FoodSearchScreen.route(
                                      mealType: MealType.forHour(now.hour),
                                      initialLoggedAt: selectedDateWithTime,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildActionPill(
                                sc: sc,
                                icon: Icons.monitor_weight_outlined,
                                label: 'Log Weight',
                                onTap: () => WeightLogModal.show(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildActionPill(
                                sc: sc,
                                icon: Icons.bolt_rounded,
                                label: 'Quick Add',
                                onTap: () => QuickAddMacrosSheet.show(
                                  context,
                                  date: selectedDate,
                                  mealType: MealType.forHour(now.hour),
                                  loggedAt: selectedDateWithTime,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // B. Adaptive Energy Expenditure + Weight Trend 2-Column Bento Row
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final textScale =
                              MediaQuery.textScalerOf(context).scale(1.0);
                          final stackCards =
                              textScale >= 1.5 || constraints.maxWidth < 360;

                          final expenditureCard = DynamicExpenditureCard(
                            expenditureState: expenditureState,
                            historySeries: expenditureSeries,
                            compact: true,
                            onTap: () => MetabolicAnalyticsSheet.show(context),
                          );
                          final weightCard = WeightTrendCard(
                            latestTrendPoint: latestTrendPoint,
                            trendSeries: weightSeries,
                            targetWeightKg: profile.targetWeightKg,
                            weeklyRatePct: profile.weeklyRateOfChangePct,
                            useLbs: useLbs,
                            compact: true,
                            onLogWeightTap: () => WeightLogModal.show(context),
                          );

                          if (stackCards) {
                            return Column(
                              children: [
                                SiqueEntrance(
                                  index: 2,
                                  child: expenditureCard,
                                ),
                                const SizedBox(height: 14),
                                SiqueEntrance(
                                  index: 3,
                                  child: weightCard,
                                ),
                              ],
                            );
                          }

                          return SiqueEntrance(
                            index: 2,
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: expenditureCard),
                                  const SizedBox(width: 12),
                                  Expanded(child: weightCard),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),

                      // D. Energy Balance Tile
                      SiqueEntrance(
                        index: 4,
                        child: _buildEnergyBalanceCard(
                          sc,
                          energyBalanceKcal,
                          hasLoggedFood: dailyNutrition.calories > 0,
                          goalType: profile.goalType,
                        ),
                      ),
                      const SizedBox(height: 110),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionPill({
    required SiqueColors sc,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    final bgColor = isPrimary ? sc.buttonBackground : sc.cardSurface;
    final fgColor = isPrimary ? sc.buttonText : sc.textPrimary;
    final iconColor = isPrimary ? sc.buttonText : sc.textSecondary;

    return SiqueBouncy(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: isPrimary
              ? null
              : Border.all(
                  color: sc.cardBorder,
                  width: 0.8,
                ),
          boxShadow: [
            BoxShadow(
              color: sc.cardShadow,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: iconColor, size: 15),
              const SizedBox(width: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEnergyBalanceCard(
    SiqueColors sc,
    int energyBalanceKcal, {
    required bool hasLoggedFood,
    required GoalType goalType,
  }) {
    final bool isBalanced = energyBalanceKcal == 0;
    final bool isDeficit = energyBalanceKcal < 0;
    final absBalance = energyBalanceKcal.abs();
    final Color badgeColor;
    final String badgeText;
    final String helperText;
    if (!hasLoggedFood) {
      badgeColor = sc.textMuted;
      badgeText = 'UNLOGGED';
      helperText =
          'No meals logged yet for this day. Log food to track your net energy balance.';
    } else if (isBalanced) {
      badgeColor = sc.textSecondary;
      badgeText = 'BALANCED';
      helperText = 'Daily intake matches your estimated daily expenditure.';
    } else if (isDeficit) {
      badgeColor = sc.activeBlueText;
      badgeText = 'DEFICIT';
      helperText =
          'Your daily net caloric deficit is supporting steady weight reduction.';
    } else {
      badgeText = 'SURPLUS';
      switch (goalType) {
        case GoalType.fatLoss:
          badgeColor = sc.calmOverBudget;
          helperText =
              'Daily intake is above estimated expenditure today. Your weekly targets adapt automatically.';
        case GoalType.muscleGain:
          badgeColor = sc.expenditure;
          helperText =
              'Your daily intake exceeds expenditure to support lean tissue accrual.';
        case GoalType.maintenance:
          badgeColor = sc.calmOverBudget;
          helperText =
              'Daily intake is slightly above estimated expenditure today.';
      }
    }

    return SiqueTonalCard(
      padding: const EdgeInsets.all(18),
      borderRadius: BorderRadius.circular(18),
      backgroundColor: sc.cardSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Energy Balance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: sc.textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedCountText(
                value: !hasLoggedFood ? 0.0 : absBalance.toDouble(),
                prefix:
                    !hasLoggedFood || isBalanced ? '' : (isDeficit ? '-' : '+'),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: badgeColor,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'kcal / day',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: sc.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            helperText,
            style: TextStyle(
              fontSize: 12,
              color: sc.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
