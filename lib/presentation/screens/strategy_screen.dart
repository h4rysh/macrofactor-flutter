import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/user_profile.dart';
import '../providers/app_providers.dart';
import '../providers/ui_query_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/sique_tonal_card.dart';
import '../widgets/strategy/checkin_history_sheet.dart';
import '../widgets/strategy/collaborative_macro_editor_sheet.dart';
import '../widgets/strategy/goal_and_metabolic_hero_card.dart';
import '../widgets/strategy/program_and_split_card.dart';
import '../widgets/strategy/strategy_preferences_sheet.dart';
import '../widgets/body_measurements_sheet.dart';
import '../widgets/weekly_challenge_card.dart';
import 'onboarding/strategy_setup_wizard.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';

/// Strategy & Coaching Screen with adherence-neutral adaptive targets,
/// 7-day calorie distribution, and weekly check-in tuning.
class StrategyScreen extends ConsumerWidget {
  const StrategyScreen({super.key});

  void _openSetupWizard(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const StrategySetupWizard(),
      ),
    );
  }

  void _openHistorySheet(BuildContext context) {
    showModalBottomSheet(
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sc.background,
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
            builder: (_, scrollController) => ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: sheetSc.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Program & Goal Settings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: sheetSc.textPrimary,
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
                Row(
                  children: [
                    Expanded(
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
                          foregroundColor: sheetSc.activeBlueText,
                          side: BorderSide(
                            color: sheetSc.activeBlue.withValues(alpha: 0.4),
                          ),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadii.mdBorderRadius,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const Key('strategy_refigure_program_btn'),
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _openSetupWizard(context);
                        },
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: const Text('Refigure Split'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: sheetSc.buttonBackground,
                          foregroundColor: sheetSc.buttonText,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadii.mdBorderRadius,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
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
            onPressed: () => _openStrategySettingsSheet(
              context,
              ref,
              program.mode,
              profile,
            ),
            icon: Icon(Icons.tune_rounded, color: sc.activeBlue),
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
            physics: const BouncingScrollPhysics(),
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isFinalized) ...[
                  SiqueEntrance(
                    index: 0,
                    child: SiqueTonalCard(
                      key: const Key('strategy_first_run_card'),
                      borderColor: sc.activeBlue.withValues(alpha: 0.45),
                      borderRadius: AppRadii.xlBorderRadius,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SET UP YOUR STRATEGY',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sc.activeBlueText,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Build your personalized calorie & macro plan',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: sc.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Answer 6 quick questions to tailor your daily targets, protein level, and workout-day split.',
                            style: TextStyle(
                              fontSize: 13,
                              color: sc.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              key: const Key('strategy_first_run_setup_btn'),
                              onPressed: () => _openSetupWizard(context),
                              icon: const Icon(Icons.auto_fix_high_rounded,
                                  size: 18),
                              label: const Text(
                                'Start Strategy Setup',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: sc.buttonBackground,
                                foregroundColor: sc.buttonText,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 13),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: AppRadii.mdBorderRadius,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // 1. Goal & Metabolic Hero Card
                const SiqueEntrance(
                  index: 0,
                  child: GoalAndMetabolicHeroCard(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 2. Program, 7-Day Split & Diet/Allergies Card
                const SiqueEntrance(
                  index: 1,
                  child: ProgramAndSplitCard(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 3. Weekly Focus Challenges (2+1)
                const SiqueEntrance(
                  index: 2,
                  child: WeeklyChallengesSection(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Compact secondary settings trigger
                OutlinedButton.icon(
                  onPressed: () => _openStrategySettingsSheet(
                    context,
                    ref,
                    program.mode,
                    profile,
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Program & Goal Settings'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: sc.textSecondary,
                    side: BorderSide(color: sc.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.mdBorderRadius,
                    ),
                  ),
                ),
                const SizedBox(height: 110),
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.xlBorderRadius,
        border: Border.all(color: sc.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COACHING MODE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: sc.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _modeDescription(activeMode),
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
            ),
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
                constraints: const BoxConstraints(minHeight: 44),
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
          Divider(color: sc.cardBorder.withValues(alpha: 0.6), height: 1),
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
                        fontWeight: FontWeight.w800,
                        color: sc.textSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pause deficit temporarily at 1.0x estimated expenditure.',
                      style: TextStyle(
                        fontSize: 11,
                        color: sc.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: profile.isInDietBreak,
                activeThumbColor: sc.expenditure,
                onChanged: (enabled) {
                  AppHaptics.selectionClick();
                  ref.read(userProfileProvider.notifier).updateProfile(
                        profile.copyWith(isInDietBreak: enabled),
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
              fontWeight: FontWeight.w800,
              color: sc.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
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
                  onSelected: (_) {
                    AppHaptics.selectionClick();
                    ref.read(userProfileProvider.notifier).updateProfile(
                          profile.copyWith(reverseDietPacing: opt.$1),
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
        return 'Fully automated check-ins. Sique optimizes your calories and macros based on your daily burn.';
      case ProgramMode.collaborative:
        return 'Guided partnership. Sique sets the weekly energy budget, and you customize day distribution and macro ratios.';
      case ProgramMode.manual:
        return 'Total freedom. You set your exact targets while the expenditure engine quietly computes your true metabolic burn.';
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
      child: SiqueBouncy(
        scaleDown: 0.94,
        onTap: () {
          AppHaptics.selectionClick();
          final profile = ref.read(userProfileProvider);
          ref.read(userProfileProvider.notifier).updateProfile(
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
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? sc.calories.withValues(alpha: 0.16)
                : sc.cardElevated,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(
              color: isSelected ? sc.calories : Colors.transparent,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: sc.calories.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? sc.calories : sc.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
