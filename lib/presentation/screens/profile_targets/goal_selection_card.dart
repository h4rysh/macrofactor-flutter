import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/validation/domain_validator.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Card allowing selection between Fat Loss, Maintenance, and Muscle Gain,
/// with real-time rate-of-change slider clamped by domain validator.
class GoalSelectionCard extends ConsumerStatefulWidget {
  const GoalSelectionCard({super.key, required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<GoalSelectionCard> createState() => _GoalSelectionCardState();
}

class _GoalSelectionCardState extends ConsumerState<GoalSelectionCard> {
  double? _draftRatePct;

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final displayRate = _draftRatePct ?? profile.weeklyRateOfChangePct;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Goal & Strategy',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: GoalType.values.map((goal) {
              final isSelected = profile.goalType == goal;
              final name = switch (goal) {
                GoalType.fatLoss => 'Fat Loss',
                GoalType.maintenance => 'Maintain',
                GoalType.muscleGain => 'Muscle Gain',
              };
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    selected: isSelected,
                    button: true,
                    label: 'Goal: $name',
                    child: ChoiceChip(
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? context.sc.buttonText
                                : context.sc.textSecondary,
                          ),
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: context.sc.activeBlue,
                      backgroundColor: context.sc.cardElevated,
                      side: BorderSide(
                        color: isSelected
                            ? context.sc.activeBlue
                            : context.sc.cardBorder,
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          AppHaptics.selectionClick();
                          final defaultRate = switch (goal) {
                            GoalType.fatLoss =>
                              profile.weeklyRateOfChangePct < 0
                                  ? DomainValidator.clampRateOfChange(
                                      profile.weeklyRateOfChangePct,
                                      goal,
                                    )
                                  : -0.5,
                            GoalType.maintenance => 0.0,
                            GoalType.muscleGain =>
                              profile.weeklyRateOfChangePct > 0
                                  ? DomainValidator.clampRateOfChange(
                                      profile.weeklyRateOfChangePct,
                                      goal,
                                    )
                                  : 0.25,
                          };
                          ref
                              .read(userProfileProvider.notifier)
                              .updateProfile(
                                profile.copyWith(
                                  goalType: goal,
                                  weeklyRateOfChangePct: defaultRate,
                                ),
                              );
                        }
                      },
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Weekly Rate of Change',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.sc.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${displayRate >= 0 ? "+" : ""}${displayRate.toStringAsFixed(2)}% / wk',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.sc.trendWeight,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: context.sc.trendWeight,
              inactiveTrackColor: context.sc.cardBorder,
              thumbColor: context.sc.trendWeight,
              trackHeight: 4,
            ),
            child: Semantics(
              label: 'Weekly Rate of Change Slider',
              value:
                  '${displayRate >= 0 ? "+" : ""}${displayRate.toStringAsFixed(2)}% per week',
              child: Slider(
                value: DomainValidator.clampRateOfChange(
                  displayRate,
                  profile.goalType,
                ).clamp(-1.5, 1.0),
                min: -1.5,
                max: 1.0,
                divisions: 50,
                onChanged: profile.goalType == GoalType.maintenance
                    ? null
                    : (val) {
                        final clamped = DomainValidator.clampRateOfChange(
                          val,
                          profile.goalType,
                        );
                        if (_draftRatePct != clamped) {
                          AppHaptics.detent();
                        }
                        setState(() => _draftRatePct = clamped);
                      },
                onChangeEnd: profile.goalType == GoalType.maintenance
                    ? null
                    : (val) {
                        final safeRate = DomainValidator.clampRateOfChange(
                          val,
                          profile.goalType,
                        );
                        AppHaptics.selectionClick();
                        setState(() => _draftRatePct = null);
                        ref
                            .read(userProfileProvider.notifier)
                            .updateProfile(
                              profile.copyWith(weeklyRateOfChangePct: safeRate),
                            );
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
