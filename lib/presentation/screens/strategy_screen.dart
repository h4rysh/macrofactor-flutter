import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/user_profile.dart';
import '../providers/app_providers.dart';
import '../providers/ui_query_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/sique_sheet_grabber.dart';
import '../widgets/sique_tonal_card.dart';
import '../widgets/strategy/checkin_history_sheet.dart';
import '../widgets/strategy/collaborative_macro_editor_sheet.dart';
import '../widgets/strategy/goal_and_metabolic_hero_card.dart';
import '../widgets/strategy/seven_day_distribution_chart.dart';
import '../widgets/strategy/strategy_preferences_sheet.dart';
import '../widgets/body_measurements_sheet.dart';
import '../widgets/weekly_challenge_card.dart';
import 'onboarding/strategy_setup_wizard.dart';
import 'profile_targets_screen.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';
import 'package:sique/presentation/widgets/sique_page_route.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Strategy & Coaching Screen with adherence-neutral adaptive targets,
/// 7-day calorie distribution, and weekly check-in tuning.
class StrategyScreen extends ConsumerWidget {
  const StrategyScreen({super.key});

  void _openSetupWizard(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StrategySetupWizard()));
  }

  void _openHistorySheet(BuildContext context) {
    showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CheckinHistorySheet(),
    );
  }

  void _openStrategySettingsSheet(
    BuildContext context,
    WidgetRef ref,
    ProgramMode activeMode,
    UserProfile profile,
  ) {
    final sc = context.sc;
    showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sc.background,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => Consumer(
        builder: (consumerCtx, sheetRef, _) {
          final liveProgram = sheetRef.watch(weeklyMacroProgramProvider);
          final liveProfile = sheetRef.watch(userProfileProvider);
          final sheetSc = consumerCtx.sc;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            builder: (_, scrollController) => SafeArea(
              top: false,
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Program & Goal Settings',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: sheetSc.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(sheetCtx),
                        icon: Icon(
                          Icons.close_rounded,
                          color: sheetSc.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SiqueTonalCard(
                    key: const Key('strategy_profile_targets_tile'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    borderRadius: AppRadii.lgBorderRadius,
                    onTap: () {
                      final nav = Navigator.of(context);
                      Navigator.pop(sheetCtx);
                      nav.push(
                        SiquePageRoute.push(
                          builder: (_) => const ProfileTargetsScreen(),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          color: sheetSc.accent,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Profile & Targets',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: sheetSc.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Stats, calorie goal & macro split',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sheetSc.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: sheetSc.textMuted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildProgramModeCard(
                    consumerCtx,
                    sheetRef,
                    liveProgram.mode,
                    liveProfile,
                  ),
                  const SizedBox(height: 16),
                  const StrategyPreferencesSection(),
                  const SizedBox(height: 16),
                  const AnthropometricsCard(),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('strategy_personalize_goal_btn'),
                      onPressed: () {
                        final nav = Navigator.of(context);
                        Navigator.pop(sheetCtx);
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const StrategySetupWizard(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Edit Goal & Diet'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: sheetSc.accent,
                        side: BorderSide(
                          color: sheetSc.accent.withValues(alpha: 0.4),
                        ),
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadii.mdBorderRadius,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final program = ref.watch(weeklyMacroProgramProvider);
    final profile = ref.watch(userProfileProvider);
    final isFinalized = ref.watch(strategyFinalizedProvider);

    return Scaffold(
      backgroundColor: sc.background,
      appBar: AppBar(
        title: const Text('Strategy'),
        actions: [
          IconButton(
            onPressed: () => _openHistorySheet(context),
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Check-In History',
          ),
          IconButton(
            key: const Key('strategy_goal_questionnaire_btn'),
            onPressed: () =>
                _openStrategySettingsSheet(context, ref, program.mode, profile),
            icon: Icon(Icons.tune_rounded, color: sc.textPrimary),
            tooltip: 'Program & Goal Settings',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: SingleChildScrollView(
            key: const PageStorageKey('strategy_scroll_view'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 10.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isFinalized) ...[
                  SiqueEntrance(
                    index: 0,
                    child: SiqueTonalCard(
                      key: const Key('strategy_first_run_card'),
                      borderColor: sc.accent.withValues(alpha: 0.3),
                      borderRadius: AppRadii.xlBorderRadius,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Set up your strategy',
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                              color: sc.activeBlueText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Build your daily target plan',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: sc.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '6 quick questions for calories, protein, and split.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: sc.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              key: const Key('strategy_first_run_setup_btn'),
                              onPressed: () => _openSetupWizard(context),
                              icon: const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Start Strategy Setup',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: sc.accent,
                                foregroundColor: sc.buttonForeground,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                // 1. Goal & Metabolic Hero Card
                SiqueEntrance(
                  index: isFinalized ? 0 : 1,
                  child: const GoalAndMetabolicHeroCard(),
                ),
                const SizedBox(height: 18),

                // 2. 7-Day Calorie Split
                SiqueEntrance(
                  index: isFinalized ? 1 : 2,
                  child: const SevenDayDistributionChart(),
                ),
                const SizedBox(height: 18),

                // 3. Weekly Focus Challenges (2+1)
                SiqueEntrance(
                  index: isFinalized ? 2 : 3,
                  child: const WeeklyChallengesSection(),
                ),
                SizedBox(height: 100 + MediaQuery.paddingOf(context).bottom),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgramModeCard(
    BuildContext context,
    WidgetRef ref,
    ProgramMode activeMode,
    UserProfile profile,
  ) {
    final sc = context.sc;
    return SiqueTonalCard(
      padding: const EdgeInsets.all(18),
      borderRadius: AppRadii.xlBorderRadius,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COACHING MODE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: sc.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _modeDescription(activeMode),
            style: TextStyle(fontSize: 12, color: sc.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildModeChip(
                context: context,
                ref: ref,
                label: 'Coached',
                mode: ProgramMode.coached,
                isSelected: activeMode == ProgramMode.coached,
              ),
              const SizedBox(width: 8),
              _buildModeChip(
                context: context,
                ref: ref,
                label: 'Collaborative',
                mode: ProgramMode.collaborative,
                isSelected: activeMode == ProgramMode.collaborative,
              ),
              const SizedBox(width: 8),
              _buildModeChip(
                context: context,
                ref: ref,
                label: 'Manual',
                mode: ProgramMode.manual,
                isSelected: activeMode == ProgramMode.manual,
              ),
            ],
          ),
          if (activeMode != ProgramMode.coached) ...[
            const SizedBox(height: 12),
            SiqueBouncy(
              scaleDown: 0.96,
              onTap: () {
                final navigator = Navigator.of(context);
                if (navigator.canPop()) {
                  navigator.pop();
                }
                CollaborativeMacroEditorSheet.show(
                  navigator.context,
                  mode: activeMode,
                );
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: sc.activeBlue.withValues(alpha: 0.14),
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(
                    color: sc.activeBlue.withValues(alpha: 0.35),
                  ),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activeMode == ProgramMode.manual
                          ? 'Configure Manual Targets'
                          : 'Customize Carb/Fat & Refeed Split',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sc.activeBlueText,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: sc.activeBlueText,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Divider(color: sc.cardBorder, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DIET BREAK WEEK',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sc.textSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pause deficit at maintenance burn',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sc.textMuted),
                    ),
                  ],
                ),
              ),
              Switch(
                value: profile.isInDietBreak,
                onChanged: (enabled) {
                  AppHaptics.selectionClick();
                  ref
                      .read(userProfileProvider.notifier)
                      .updateProfile(
                        profile.copyWith(
                          isInDietBreak: enabled,
                          reverseDietPacing: enabled
                              ? 'none'
                              : profile.reverseDietPacing,
                        ),
                      );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'REVERSE DIET PACING',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: sc.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final opt in const [
                ('none', 'Off'),
                ('conservative', '+2.5%/wk'),
                ('moderate', '+5%/wk'),
                ('aggressive', '+8%/wk'),
              ])
                ChoiceChip(
                  label: Text(
                    opt.$2,
                    style: TextStyle(
                      fontSize: 11,
                      color: profile.reverseDietPacing == opt.$1
                          ? sc.textPrimary
                          : sc.textSecondary,
                    ),
                  ),
                  selected: profile.reverseDietPacing == opt.$1,
                  selectedColor: sc.expenditure.withValues(alpha: 0.22),
                  checkmarkColor: sc.activeBlueText,
                  onSelected: (_) {
                    AppHaptics.selectionClick();
                    ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
                          profile.copyWith(
                            reverseDietPacing: opt.$1,
                            isInDietBreak: opt.$1 != 'none'
                                ? false
                                : profile.isInDietBreak,
                          ),
                        );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _modeDescription(ProgramMode mode) {
    switch (mode) {
      case ProgramMode.coached:
        return 'Automatic weekly calorie and macro updates.';
      case ProgramMode.collaborative:
        return 'Auto energy budget with custom macro splits.';
      case ProgramMode.manual:
        return 'Set your own targets while burn updates quietly.';
    }
  }

  Widget _buildModeChip({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required ProgramMode mode,
    required bool isSelected,
  }) {
    final sc = context.sc;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '$label coaching mode',
        child: SiqueBouncy(
          scaleDown: 0.94,
          haptic: SiqueHaptic.selection,
          onTap: () {
            final profile = ref.read(userProfileProvider);
            ref
                .read(userProfileProvider.notifier)
                .updateProfile(
                  profile.copyWith(
                    programMode: mode,
                    clearCustom: mode != ProgramMode.manual,
                  ),
                );

            final program = ref.read(weeklyMacroProgramProvider);
            final updatedProgram = program.copyWith(
              mode: mode,
              clearCarbShareOverride: mode != ProgramMode.collaborative,
            );
            ref
                .read(weeklyMacroProgramProvider.notifier)
                .updateProgram(updatedProgram);
          },
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? sc.accentSoft : sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
              border: Border.all(
                color: isSelected ? sc.accent : Colors.transparent,
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? sc.activeBlueText : sc.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
