import 'package:flutter/material.dart';
import '../../../domain/models/macro_program.dart';
import '../../../domain/models/user_profile.dart';
import '../../theme/app_theme.dart';
import 'wizard_input_tiles.dart';

/// Step 5: Live Algorithmic Program Preview & Confirmation.
class WizardPreviewStep extends StatelessWidget {
  const WizardPreviewStep({
    super.key,
    required this.previewProgram,
    required this.tdee,
    required this.programStyle,
    required this.programMode,
    required this.dietaryPref,
  });

  final WeeklyMacroProgram previewProgram;
  final double tdee;
  final MacroProgramStyle programStyle;
  final ProgramMode programMode;
  final String dietaryPref;

  @override
  Widget build(BuildContext context) {
    final workoutDay = previewProgram.days.firstWhere(
      (d) => d.isWorkoutDay,
      orElse: () => previewProgram.days.first,
    );
    final restDay = previewProgram.days.firstWhere(
      (d) => !d.isWorkoutDay,
      orElse: () => previewProgram.days.first,
    );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Your Custom Strategy',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Personalised targets calibrated to your physiology and preferences.',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 24),

        // Hero Metric Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.sc.cardSurface,
            borderRadius: AppRadii.xlBorderRadius,
            border: Border.all(color: context.sc.cardBorder, width: 1),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Estimated Daily Burn',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.sc.textSecondary,
                    ),
                  ),
                  Text(
                    '${tdee.toStringAsFixed(0)} kcal',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.sc.expenditure,
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daily Average Target',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.sc.textSecondary,
                    ),
                  ),
                  Text(
                    '${previewProgram.dailyAverageCalories.toStringAsFixed(0)} kcal',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: context.sc.calories,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Workout vs Rest Day Breakdown
        Text(
          'Day-to-Day Distribution',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildDayTargetCard(
                context: context,
                title: 'Workout Days',
                target: workoutDay,
                isWorkout: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildDayTargetCard(
                context: context,
                title: 'Rest Days',
                target: restDay,
                isWorkout: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Program Metadata Badges
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            WizardMacroBadge(text: 'Style: ${programStyle.displayName}'),
            WizardMacroBadge(text: 'Mode: ${programMode.displayName}'),
            WizardMacroBadge(
                text:
                    'Diet: ${dietaryPref.replaceAll('_', ' ').toUpperCase()}'),
          ],
        ),
      ],
    );
  }

  Widget _buildDayTargetCard({
    required BuildContext context,
    required String title,
    required DayMacroTarget target,
    required bool isWorkout,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(
          color: isWorkout
              ? context.sc.calories.withValues(alpha: 0.35)
              : context.sc.cardBorder,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isWorkout
                    ? Icons.fitness_center_rounded
                    : Icons.bedtime_outlined,
                size: 16,
                color:
                    isWorkout ? context.sc.calories : context.sc.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color:
                      isWorkout ? context.sc.calories : context.sc.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${target.calories.toStringAsFixed(0)} kcal',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'P: ${target.proteinGrams.toStringAsFixed(0)}g | C: ${target.carbsGrams.toStringAsFixed(0)}g | F: ${target.fatGrams.toStringAsFixed(0)}g',
            style: TextStyle(
              fontSize: 12,
              color: context.sc.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
