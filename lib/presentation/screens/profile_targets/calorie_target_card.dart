import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Card for customizing or resetting daily caloric targets.
class CalorieTargetCard extends StatefulWidget {
  const CalorieTargetCard({
    super.key,
    required this.ref,
    required this.profile,
    required this.expenditureKcal,
    required this.target,
  });

  final WidgetRef ref;
  final UserProfile profile;
  final double expenditureKcal;
  final MacroTarget target;

  @override
  State<CalorieTargetCard> createState() => _CalorieTargetCardState();
}

class _CalorieTargetCardState extends State<CalorieTargetCard> {
  double? _draftCalories;

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final ref = widget.ref;
    final target = widget.target;
    final isCustom = profile.customCalories != null;
    final currentTarget = _draftCalories ?? target.calories;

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Daily Caloric Target',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        isCustom
                            ? 'Custom Override Active'
                            : 'Based on your daily burn and goal',
                        style: TextStyle(
                          fontSize: 12,
                          color: isCustom
                              ? context.sc.warning
                              : context.sc.expenditure,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isCustom) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    AppHaptics.selectionClick();
                    ref.read(userProfileProvider.notifier).updateProfile(
                          profile.copyWith(
                            programMode: ProgramMode.coached,
                            clearCustom: true,
                          ),
                        );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Reset',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.sc.activeBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    currentTarget.toStringAsFixed(0),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      color: context.sc.calories,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'kcal / day',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.sc.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: context.sc.calories,
              inactiveTrackColor: context.sc.cardBorder,
              thumbColor: context.sc.calories,
              trackHeight: 4,
            ),
            child: Slider(
              value: currentTarget.clamp(1000.0, 4000.0),
              min: 1000.0,
              max: 4000.0,
              divisions: 120,
              semanticFormatterCallback: (v) => '${v.round()} calories per day',
              onChanged: (val) {
                setState(() => _draftCalories = val.roundToDouble());
              },
              onChangeEnd: (val) {
                final committed = val.roundToDouble();
                AppHaptics.selectionClick();
                setState(() => _draftCalories = null);
                ref.read(userProfileProvider.notifier).updateProfile(
                      profile.copyWith(
                        programMode: ProgramMode.manual,
                        customCalories: committed,
                      ),
                    );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('1,000 kcal',
                      style:
                          TextStyle(fontSize: 11, color: context.sc.textMuted)),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text('4,000 kcal',
                      style:
                          TextStyle(fontSize: 11, color: context.sc.textMuted)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
