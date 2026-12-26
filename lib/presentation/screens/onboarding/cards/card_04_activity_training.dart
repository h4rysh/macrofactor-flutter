import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 4: Activity & Training (Daily activity + weekly workouts; reveals training days inline only if workouts > 0).
class Card04ActivityTraining extends StatefulWidget {
  const Card04ActivityTraining({
    super.key,
    required this.initialActivity,
    required this.initialWorkoutDays,
    required this.onActivityTrainingChanged,
    required this.onNext,
  });

  final String initialActivity;
  final Set<int> initialWorkoutDays;
  final void Function({
    required String dailyActivity,
    required Set<int> workoutDays,
  })
  onActivityTrainingChanged;
  final VoidCallback onNext;

  @override
  State<Card04ActivityTraining> createState() => _Card04ActivityTrainingState();
}

class _Card04ActivityTrainingState extends State<Card04ActivityTraining> {
  late String _dailyActivity;
  late int _workoutCount;
  late Set<int> _workoutDays;

  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    _dailyActivity = widget.initialActivity;
    _workoutDays = Set<int>.from(widget.initialWorkoutDays);
    _workoutCount = _workoutDays.length;
  }

  void _notifyUpdate() {
    widget.onActivityTrainingChanged(
      dailyActivity: _dailyActivity,
      workoutDays: _workoutCount > 0 ? _workoutDays : <int>{},
    );
  }

  void _setWorkoutCount(int count) {
    setState(() {
      _workoutCount = count;
      if (count == 0) {
        _workoutDays.clear();
      } else {
        // Preset canonical days if empty
        if (_workoutDays.isEmpty) {
          if (count == 3) {
            _workoutDays = {1, 3, 5}; // Mon, Wed, Fri
          } else if (count == 4) {
            _workoutDays = {1, 2, 4, 5};
          } else if (count == 5) {
            _workoutDays = {1, 2, 3, 4, 5};
          } else {
            _workoutDays = List.generate(count, (i) => i + 1).toSet();
          }
        } else if (_workoutDays.length > count) {
          _workoutDays = _workoutDays.take(count).toSet();
        } else if (_workoutDays.length < count) {
          for (var i = 1; i <= 7; i++) {
            if (!_workoutDays.contains(i)) {
              _workoutDays.add(i);
              if (_workoutDays.length == count) break;
            }
          }
        }
      }
    });
    _notifyUpdate();
  }

  void _toggleDay(int day) {
    setState(() {
      if (_workoutDays.contains(day)) {
        if (_workoutDays.length > 1) {
          _workoutDays.remove(day);
          _workoutCount = _workoutDays.length;
        }
      } else {
        _workoutDays.add(day);
        _workoutCount = _workoutDays.length;
      }
    });
    _notifyUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              Text(
                'EXPENDITURE PRIORS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Activity & Training Schedule',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sets your starting daily burn.',
                style: TextStyle(fontSize: 14, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 18),

              // Section 1: Daily Activity (NEAT)
              Text(
                'Daily Baseline Activity (Non-Exercise)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              _buildActivityOption(
                slug: 'sedentary',
                title: 'Sedentary',
                subtitle: 'Desk work, minimal steps (~1.20× BMR)',
                icon: Icons.chair_rounded,
              ),
              const SizedBox(height: 8),
              _buildActivityOption(
                slug: 'light',
                title: 'Lightly Active',
                subtitle: '5,000–7,000 steps/day (~1.35× BMR)',
                icon: Icons.directions_walk_rounded,
              ),
              const SizedBox(height: 8),
              _buildActivityOption(
                slug: 'moderate',
                title: 'Moderately Active',
                subtitle: '8,000–12,000 steps/day (~1.50× BMR)',
                icon: Icons.directions_run_rounded,
              ),
              const SizedBox(height: 8),
              _buildActivityOption(
                slug: 'very_active',
                title: 'Very Active',
                subtitle: 'Physical job, >12,000 steps (~1.70× BMR)',
                icon: Icons.bolt_rounded,
              ),
              const SizedBox(height: 22),

              // Section 2: Weekly Training
              Text(
                'Weekly Training Frequency',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.sc.cardSurface,
                  borderRadius: AppRadii.lgBorderRadius,
                  border: Border.all(color: context.sc.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Weekly Training',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: context.sc.textPrimary,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            _workoutCount == 0
                                ? '0 days (Rest only)'
                                : '$_workoutCount ${_workoutCount == 1 ? "day" : "days"} / week',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.sc.activeBlueText,
                            ),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Quick count selector 0..7 (4x2 grid for >=44dp targets)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(8, (i) {
                        final isSelected = _workoutCount == i;
                        return Semantics(
                          button: true,
                          selected: isSelected,
                          label:
                              '$i training ${i == 1 ? 'day' : 'days'} per week',
                          excludeSemantics: true,
                          onTap: () {
                            AppHaptics.selectionClick();
                            _setWorkoutCount(i);
                          },
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              AppHaptics.selectionClick();
                              _setWorkoutCount(i);
                            },
                            child: AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 160),
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? context.sc.accent
                                    : context.sc.cardElevated,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? context.sc.accent
                                      : context.sc.cardBorder,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$i',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? context.sc.buttonText
                                      : context.sc.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),

                    // Inline Training Days Selector: ONLY REVEALED IF WORKOUTS > 0
                    if (_workoutCount > 0) ...[
                      const SizedBox(height: 16),
                      Divider(color: context.sc.cardBorder, height: 1),
                      const SizedBox(height: 14),
                      Text(
                        'Select Training Days',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.sc.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: List.generate(7, (idx) {
                          final dayNum = idx + 1; // 1 = Mon, 7 = Sun
                          final isTraining = _workoutDays.contains(dayNum);
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                left: idx == 0 ? 0 : 2,
                                right: idx == 6 ? 0 : 2,
                              ),
                              child: SiqueBouncy(
                                scaleDown: 0.90,
                                onTap: () {
                                  AppHaptics.selectionClick();
                                  _toggleDay(dayNum);
                                },
                                child: AnimatedContainer(
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 160),
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isTraining
                                        ? context.sc.activeBlue.withValues(
                                            alpha: 0.18,
                                          )
                                        : context.sc.cardElevated,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isTraining
                                          ? context.sc.activeBlue
                                          : context.sc.cardBorder,
                                      width: isTraining ? 1.5 : 1.0,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _dayNames[idx],
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isTraining
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isTraining
                                            ? context.sc.activeBlue
                                            : context.sc.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        // Pinned sticky bottom CTA bar: guaranteed visible without scrolling
        SiqueFrostedChrome(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: SizedBox(
            width: double.infinity,
            child: SiqueTonalCard(
              key: const Key('onboarding_card_4_continue_btn'),
              onTap: () {
                _notifyUpdate();
                widget.onNext();
              },
              backgroundColor: context.sc.buttonBackground,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Continue to nutrition preferences',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.sc.buttonText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityOption({
    required String slug,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _dailyActivity == slug;

    return SiqueBouncy(
      onTap: () {
        AppHaptics.selectionClick();
        setState(() => _dailyActivity = slug);
        _notifyUpdate();
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? context.sc.activeBlue.withValues(alpha: 0.12)
              : context.sc.cardSurface,
          borderRadius: AppRadii.lgBorderRadius,
          border: Border.all(
            color: isSelected ? context.sc.activeBlue : context.sc.cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.sc.activeBlue.withValues(alpha: 0.25)
                    : context.sc.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected
                    ? context.sc.activeBlue
                    : context.sc.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? context.sc.activeBlue
                          : context.sc.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.sc.textSecondary,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                color: context.sc.activeBlue,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
