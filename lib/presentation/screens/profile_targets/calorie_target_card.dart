import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Card for customizing or resetting daily caloric targets.
class CalorieTargetCard extends ConsumerStatefulWidget {
  const CalorieTargetCard({
    super.key,
    required this.profile,
    required this.expenditureKcal,
    required this.target,
  });

  final UserProfile profile;
  final double expenditureKcal;
  final MacroTarget target;

  @override
  ConsumerState<CalorieTargetCard> createState() => _CalorieTargetCardState();
}

class _CalorieTargetCardState extends ConsumerState<CalorieTargetCard> {
  double? _draftCalories;
  bool _isDraggingSlider = false;

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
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
                    ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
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
                        color: context.sc.activeBlueText,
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
          Builder(
            builder: (context) {
              final minKcal = profile.calorieFloor.clamp(1000.0, 1800.0);
              final rawMax = currentTarget > 4500.0
                  ? ((currentTarget + 500.0) / 100.0).ceil() * 100.0
                  : 5000.0;
              final maxKcal = rawMax > minKcal + 200.0
                  ? rawMax
                  : minKcal + 500.0;
              final divisions = ((maxKcal - minKcal) / 25.0).round().clamp(
                1,
                200,
              );
              String fmtKcal(double v) =>
                  '${v.round().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} kcal';
              final disableAnimations = MediaQuery.disableAnimationsOf(context);
              return Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _isDraggingSlider ? 11.5 : 9.5),
                    duration: disableAnimations
                        ? Duration.zero
                        : AppMotion.micro,
                    curve: AppMotion.easeOut,
                    builder: (context, radius, child) {
                      return SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: context.sc.calories,
                          inactiveTrackColor: context.sc.cardBorder,
                          thumbColor: context.sc.calories,
                          trackHeight: 4,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: radius,
                          ),
                        ),
                        child: child!,
                      );
                    },
                    child: Slider(
                      value: currentTarget.clamp(minKcal, maxKcal),
                      min: minKcal,
                      max: maxKcal,
                      divisions: divisions,
                      semanticFormatterCallback: (v) =>
                          '${v.round()} calories per day',
                      onChangeStart: (_) {
                        if (!_isDraggingSlider) {
                          setState(() => _isDraggingSlider = true);
                        }
                      },
                      onChanged: (val) {
                        final rounded = val.roundToDouble();
                        if (_draftCalories != rounded) {
                          AppHaptics.detent();
                        }
                        setState(() => _draftCalories = rounded);
                      },
                      onChangeEnd: (val) {
                        final committed = val.roundToDouble();
                        AppHaptics.selectionClick();
                        setState(() {
                          _draftCalories = null;
                          _isDraggingSlider = false;
                        });
                        ref
                            .read(userProfileProvider.notifier)
                            .updateProfile(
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
                          child: Text(
                            fmtKcal(minKcal),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.sc.textMuted,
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
                            fmtKcal(maxKcal),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.sc.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
