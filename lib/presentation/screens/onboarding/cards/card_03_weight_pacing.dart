import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/algorithms/goal_eta_calculator.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/validation/domain_validator.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 3: Weight Goal & Dynamic Rate Pacing (live kcal/day preview + BMI guardrail).
class Card03WeightPacing extends StatefulWidget {
  const Card03WeightPacing({
    super.key,
    required this.goalType,
    required this.currentWeightKg,
    required this.heightCm,
    required this.initialTargetWeightKg,
    required this.initialRatePct,
    required this.onPacingChanged,
    required this.onNext,
    this.useImperialUnits = false,
  });

  final GoalType goalType;
  final double currentWeightKg;
  final double heightCm;
  final double initialTargetWeightKg;
  final double initialRatePct;
  final bool useImperialUnits;
  final void Function({required double targetWeightKg, required double ratePct})
  onPacingChanged;
  final VoidCallback onNext;

  @override
  State<Card03WeightPacing> createState() => _Card03WeightPacingState();
}

class _Card03WeightPacingState extends State<Card03WeightPacing> {
  late double _targetWeightKg;
  late double _ratePct;
  bool _isNumericInputValid = true;
  late TextEditingController _targetWeightController;

  @override
  void initState() {
    super.initState();
    if (widget.goalType == GoalType.maintenance) {
      _targetWeightKg = widget.currentWeightKg;
      _ratePct = 0.0;
    } else {
      _targetWeightKg = widget.initialTargetWeightKg;
      _ratePct = widget.initialRatePct;
    }
    _targetWeightController = TextEditingController(
      text: UnitFormatter.formatWeightValue(
        _targetWeightKg,
        useLbs: widget.useImperialUnits,
      ),
    );
  }

  @override
  void didUpdateWidget(Card03WeightPacing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.goalType != oldWidget.goalType) {
      setState(() {
        if (widget.goalType == GoalType.maintenance) {
          _targetWeightKg = widget.currentWeightKg;
          _ratePct = 0.0;
        } else {
          _targetWeightKg = widget.goalType == GoalType.fatLoss
              ? (widget.currentWeightKg - 5.0).clamp(30.0, 300.0)
              : (widget.currentWeightKg + 5.0).clamp(30.0, 300.0);
          _ratePct = widget.goalType == GoalType.fatLoss ? -0.5 : 0.35;
        }
        _isNumericInputValid = true;
        _targetWeightController.text = UnitFormatter.formatWeightValue(
          _targetWeightKg,
          useLbs: widget.useImperialUnits,
        );
      });
    } else if (widget.useImperialUnits != oldWidget.useImperialUnits) {
      setState(() {
        _isNumericInputValid = true;
        _targetWeightController.text = UnitFormatter.formatWeightValue(
          _targetWeightKg,
          useLbs: widget.useImperialUnits,
        );
      });
    }
  }

  @override
  void dispose() {
    _targetWeightController.dispose();
    super.dispose();
  }

  void _notifyUpdate() {
    widget.onPacingChanged(targetWeightKg: _targetWeightKg, ratePct: _ratePct);
  }

  bool get _isUnderweightWarning {
    if (widget.goalType != GoalType.fatLoss) return false;
    return DomainValidator.isUnderweightBmi(_targetWeightKg, widget.heightCm);
  }

  bool get _isDirectionWarning {
    if (widget.goalType == GoalType.fatLoss &&
        _targetWeightKg > widget.currentWeightKg) {
      return true;
    }
    if (widget.goalType == GoalType.muscleGain &&
        _targetWeightKg < widget.currentWeightKg) {
      return true;
    }
    return false;
  }

  bool get _isValid {
    if (widget.goalType != GoalType.maintenance && !_isNumericInputValid) {
      return false;
    }
    if (_isUnderweightWarning) return false;
    if (_isDirectionWarning) return false;
    if (_targetWeightKg < DomainValidator.minWeightKg ||
        _targetWeightKg > DomainValidator.maxWeightKg) {
      return false;
    }
    return true;
  }

  int get _dailyKcalDelta {
    if (widget.goalType == GoalType.maintenance) return 0;
    return GoalEtaCalculator.estimateLinear(
      currentWeightKg: widget.currentWeightKg,
      targetWeightKg: _targetWeightKg,
      weeklyRatePct: _ratePct,
    ).dailyKcalDelta;
  }

  String get _projectedFinishDate {
    if (widget.goalType == GoalType.maintenance) return 'Ongoing equilibrium';
    final estimate = GoalEtaCalculator.estimateLinear(
      currentWeightKg: widget.currentWeightKg,
      targetWeightKg: _targetWeightKg,
      weeklyRatePct: _ratePct,
      now: clock.now(),
      atGoalThresholdKg: 0.01,
      minWeeklyKgDelta: 0.01,
      maxWeeks: 520,
    );
    if (estimate.weeks == null || estimate.estimatedDate == null) {
      return 'Ongoing pace';
    }
    return 'Est. finish: ${DateFormat('MMM yyyy').format(estimate.estimatedDate!)} (~${estimate.weeks} wks)';
  }

  @override
  Widget build(BuildContext context) {
    final isMaintenance = widget.goalType == GoalType.maintenance;
    final isFatLoss = widget.goalType == GoalType.fatLoss;

    return Column(
      children: [
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              Text(
                'TARGET & PACING',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Weight Goal & Dynamic Rate',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pick your target weight and weekly pace.',
                style: TextStyle(fontSize: 14, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 18),

              // Current vs Target Weight Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.sc.cardSurface,
                  borderRadius: AppRadii.lgBorderRadius,
                  border: Border.all(color: context.sc.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Weight',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.sc.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              UnitFormatter.formatWeight(
                                widget.currentWeightKg,
                                useLbs: widget.useImperialUnits,
                              ),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: context.sc.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: context.sc.textMuted,
                        size: 20,
                      ),
                    ),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Target Weight',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.sc.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            UnitFormatter.formatWeight(
                              _targetWeightKg,
                              useLbs: widget.useImperialUnits,
                            ),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: isFatLoss
                                  ? context.sc.calories
                                  : (isMaintenance
                                        ? context.sc.expenditure
                                        : context.sc.trendWeight),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Target Weight Input
              if (!isMaintenance) ...[
                Text(
                  UnitFormatter.targetWeightLabel(
                    useLbs: widget.useImperialUnits,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: context.sc.cardSurface,
                    borderRadius: AppRadii.lgBorderRadius,
                    border: Border.all(
                      color: _isUnderweightWarning
                          ? context.sc.calories
                          : context.sc.cardBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('step_15_target_weight_input'),
                          controller: _targetWeightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(6),
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*[\.,]?\d*'),
                            ),
                          ],
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: widget.useImperialUnits
                                ? '154.0'
                                : '70.0',
                          ),
                          onChanged: (val) {
                            final parsed = double.tryParse(
                              val.trim().replaceAll(',', '.'),
                            );
                            final maxDisplay = widget.useImperialUnits
                                ? 771.6
                                : 350.0;
                            if (parsed != null &&
                                parsed.isFinite &&
                                parsed > 0 &&
                                parsed <= maxDisplay) {
                              final kg = widget.useImperialUnits
                                  ? UnitFormatter.lbsToKg(parsed)
                                  : parsed;
                              setState(() {
                                _targetWeightKg = kg;
                                _isNumericInputValid = true;
                              });
                              _notifyUpdate();
                            } else {
                              setState(() => _isNumericInputValid = false);
                            }
                          },
                        ),
                      ),
                      Text(
                        UnitFormatter.weightUnit(
                          useLbs: widget.useImperialUnits,
                        ).toUpperCase(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Goal Direction Consistency Guardrail Banner
              if (_isDirectionWarning) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('step_15_direction_guardrail_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.sc.calories.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(
                      color: context.sc.calories.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: context.sc.calories,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.goalType == GoalType.fatLoss
                              ? 'Fat loss goal requires target weight lower than current weight (${UnitFormatter.formatWeight(widget.currentWeightKg, useLbs: widget.useImperialUnits)}).'
                              : 'Muscle gain goal requires target weight higher than current weight (${UnitFormatter.formatWeight(widget.currentWeightKg, useLbs: widget.useImperialUnits)}).',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.sc.calories,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // BMI Underweight Clinical Guardrail Banner
              if (_isUnderweightWarning) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('step_15_bmi_guardrail_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.sc.calories.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(
                      color: context.sc.calories.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: context.sc.calories,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Target weight ${UnitFormatter.formatWeight(_targetWeightKg, useLbs: widget.useImperialUnits)} places BMI in the clinical underweight range (< 18.5). Safe minimum target is ${UnitFormatter.formatWeight(DomainValidator.minSafeWeightKg(widget.heightCm), useLbs: widget.useImperialUnits)}.',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.sc.calories,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () {
                          AppHaptics.lightImpact();
                          final minSafe = DomainValidator.minSafeWeightKg(
                            widget.heightCm,
                          );
                          setState(() {
                            _targetWeightKg = minSafe;
                            _isNumericInputValid = true;
                            _targetWeightController.text =
                                UnitFormatter.formatWeightValue(
                                  minSafe,
                                  useLbs: widget.useImperialUnits,
                                );
                          });
                          _notifyUpdate();
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: context.sc.calories,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Set to safe minimum (${UnitFormatter.formatWeight(DomainValidator.minSafeWeightKg(widget.heightCm), useLbs: widget.useImperialUnits)})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.sc.buttonForeground,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // 3 Pacing Preset Pills
              if (!isMaintenance) ...[
                Row(
                  children: [
                    _buildPacingPill(
                      label: 'Steady',
                      rate: isFatLoss ? -0.25 : 0.15,
                      subtitle: isFatLoss ? '-0.25%/wk' : '+0.15%/wk',
                    ),
                    const SizedBox(width: 8),
                    _buildPacingPill(
                      label: 'Recommended',
                      rate: isFatLoss ? -0.50 : 0.25,
                      subtitle: isFatLoss ? '-0.50%/wk' : '+0.25%/wk',
                    ),
                    const SizedBox(width: 8),
                    _buildPacingPill(
                      label: 'Focused',
                      rate: isFatLoss ? -0.75 : 0.40,
                      subtitle: isFatLoss ? '-0.75%/wk' : '+0.40%/wk',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Dynamic Rate Pacing Slider & Live Kcal Preview
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Weekly Rate of Change',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isMaintenance
                        ? '0.0% / wk (Maintenance)'
                        : '${_ratePct > 0 ? "+" : ""}${_ratePct.toStringAsFixed(2)}% / wk',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isFatLoss
                          ? context.sc.calories
                          : (isMaintenance
                                ? context.sc.expenditure
                                : context.sc.trendWeight),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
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
                  children: [
                    if (!isMaintenance)
                      Slider(
                        key: const Key('step_16_rate_slider'),
                        value: _ratePct.clamp(
                          isFatLoss ? -1.50 : 0.10,
                          isFatLoss ? -0.20 : 0.80,
                        ),
                        min: isFatLoss ? -1.50 : 0.10,
                        max: isFatLoss ? -0.20 : 0.80,
                        divisions: isFatLoss ? 26 : 14,
                        activeColor: isFatLoss
                            ? context.sc.calories
                            : context.sc.trendWeight,
                        inactiveColor: context.sc.cardBorder,
                        onChanged: (val) {
                          final oldStep = (_ratePct / 0.05).round();
                          final newStep = (val / 0.05).round();
                          if (oldStep != newStep) {
                            AppHaptics.selectionClick();
                          }
                          setState(() => _ratePct = val);
                          _notifyUpdate();
                        },
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Balances intake with your daily burn (0.0%/wk).',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.sc.textSecondary,
                          ),
                        ),
                      ),
                    Divider(color: context.sc.cardBorder, height: 20),

                    // Live kcal/day Delta Preview Pill & Finish Date
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: context.sc.cardElevated,
                        borderRadius: AppRadii.mdBorderRadius,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                isFatLoss
                                    ? Icons.local_fire_department_rounded
                                    : (isMaintenance
                                          ? Icons.balance_rounded
                                          : Icons.trending_up_rounded),
                                size: 18,
                                color: isFatLoss
                                    ? context.sc.calories
                                    : (isMaintenance
                                          ? context.sc.expenditure
                                          : context.sc.trendWeight),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isMaintenance
                                      ? 'Equilibrium Pace: 0 kcal deviation'
                                      : (isFatLoss
                                            ? 'Estimated Deficit: ~$_dailyKcalDelta kcal/day'
                                            : 'Estimated Surplus: ~$_dailyKcalDelta kcal/day'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: context.sc.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.flag_outlined,
                                size: 16,
                                color: context.sc.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _projectedFinishDate,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.sc.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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
              key: const Key('step_15_continue_btn'),
              onTap: _isValid
                  ? () {
                      _notifyUpdate();
                      widget.onNext();
                    }
                  : null,
              backgroundColor: _isValid
                  ? context.sc.buttonBackground
                  : context.sc.cardElevated,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  _isValid
                      ? 'Continue to activity & training'
                      : 'Enter a valid target weight',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _isValid
                        ? context.sc.buttonText
                        : context.sc.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPacingPill({
    required String label,
    required double rate,
    required String subtitle,
  }) {
    final isSelected = (_ratePct - rate).abs() < 0.025;

    return Expanded(
      child: SiqueBouncy(
        haptic: SiqueHaptic.selection,
        onTap: () {
          setState(() => _ratePct = rate);
          _notifyUpdate();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? context.sc.calories.withValues(alpha: 0.15)
                : context.sc.cardSurface,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(
              color: isSelected ? context.sc.calories : context.sc.cardBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? context.sc.calories
                      : context.sc.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: context.sc.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
