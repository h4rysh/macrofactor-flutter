import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/domain/legal/legal_copy.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 6: Personalized TDEE & Macro Blueprint Reveal (Value delivery).
class Card06TdeeBlueprint extends StatefulWidget {
  const Card06TdeeBlueprint({
    super.key,
    required this.tdeeKcal,
    required this.bmrKcal,
    required this.targetCalories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.initialOverrideKcal,
    required this.initialDistributionMode,
    required this.workoutDays,
    required this.onBlueprintChanged,
    required this.onNext,
  });

  final double tdeeKcal;
  final double bmrKcal;
  final double targetCalories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double? initialOverrideKcal;
  final String initialDistributionMode;
  final Set<int> workoutDays;
  final void Function({
    required double? customTdeeOverride,
    required String distributionMode,
  })
  onBlueprintChanged;
  final VoidCallback onNext;

  @override
  State<Card06TdeeBlueprint> createState() => _Card06TdeeBlueprintState();
}

class _Card06TdeeBlueprintState extends State<Card06TdeeBlueprint> {
  late bool _hasOverride;
  late double? _customTdee;
  late String _distributionMode;
  bool _disclaimerAccepted = false;
  late TextEditingController _overrideController;

  @override
  void initState() {
    super.initState();
    _customTdee = widget.initialOverrideKcal;
    _hasOverride = _customTdee != null && _customTdee! > 0;
    _distributionMode = widget.initialDistributionMode;
    _overrideController = TextEditingController(
      text: _customTdee != null ? _customTdee!.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _overrideController.dispose();
    super.dispose();
  }

  void _notifyUpdate() {
    widget.onBlueprintChanged(
      customTdeeOverride: _hasOverride ? _customTdee : null,
      distributionMode: _distributionMode,
    );
  }

  double get _effectiveTdee =>
      (_hasOverride && _customTdee != null && _customTdee! > 0)
      ? _customTdee!
      : widget.tdeeKcal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              Text(
                'YOUR BLUEPRINT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Personalized Metabolic Profile',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Built from your resting burn and activity.',
                style: TextStyle(fontSize: 14, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 18),

              // Section A: TDEE & Target Calories Hero Container
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      context.sc.accent.withValues(
                        alpha: Theme.of(context).brightness == Brightness.light
                            ? 0.06
                            : 0.14,
                      ),
                      context.sc.cardSurface,
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: AppRadii.xlBorderRadius,
                  border: Border.all(
                    color: context.sc.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'DAILY TARGET CALORIES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: context.sc.activeBlueText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedCountText(
                      value: widget.targetCalories,
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'kcal / day',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.sc.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Divider(color: context.sc.cardBorder, height: 1),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildSubMetric(
                          label: 'Resting BMR',
                          value: '${widget.bmrKcal.round()} kcal',
                          color: context.sc.textSecondary,
                        ),
                        Container(
                          width: 1,
                          height: 28,
                          color: context.sc.cardBorder,
                        ),
                        _buildSubMetric(
                          label: 'Daily Energy Burn',
                          value: '${_effectiveTdee.round()} kcal',
                          color: context.sc.expenditure,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section B: Optional TDEE Override Toggle
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.sc.cardSurface,
                  borderRadius: AppRadii.lgBorderRadius,
                  border: Border.all(color: context.sc.cardBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Known Burn Override',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.sc.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Use your own known daily burn.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.sc.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch(
                          key: const Key('step_13_override_toggle'),
                          value: _hasOverride,
                          activeTrackColor: context.sc.activeBlue,
                          onChanged: (val) {
                            AppHaptics.selectionClick();
                            setState(() {
                              _hasOverride = val;
                              if (!val) _customTdee = null;
                            });
                            _notifyUpdate();
                          },
                        ),
                      ],
                    ),
                    if (_hasOverride) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Enter known expenditure (kcal/day)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.sc.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('step_13_override_input'),
                        controller: _overrideController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                        ],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. 2400',
                          errorText:
                              (_hasOverride &&
                                  _overrideController.text.isNotEmpty &&
                                  _customTdee == null)
                              ? 'Must be between 800 and 6,000 kcal/day'
                              : null,
                          filled: true,
                          fillColor: context.sc.cardElevated,
                          border: OutlineInputBorder(
                            borderRadius: AppRadii.mdBorderRadius,
                            borderSide: BorderSide(
                              color: context.sc.cardBorder,
                            ),
                          ),
                        ),
                        onChanged: (val) {
                          final sanitized = val.replaceAll(',', '').trim();
                          final parsed = double.tryParse(sanitized);
                          setState(() {
                            if (parsed != null &&
                                parsed >= 800 &&
                                parsed <= 6000) {
                              _customTdee = parsed;
                            } else {
                              _customTdee = null;
                            }
                          });
                          _notifyUpdate();
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section C: Macronutrient Breakdown
              Text(
                'Target Macronutrients',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildMacroCard(
                      label: 'Protein',
                      grams: widget.proteinGrams,
                      color: context.sc.protein,
                      icon: Icons.egg_alt_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMacroCard(
                      label: 'Carbs',
                      grams: widget.carbsGrams,
                      color: context.sc.carbs,
                      icon: Icons.grain_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMacroCard(
                      label: 'Fat',
                      grams: widget.fatGrams,
                      color: context.sc.fat,
                      icon: Icons.opacity_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Section D: Calorie Distribution Mode (Even vs Shifted)
              Text(
                'Calorie Distribution',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildDistributionOption(
                      key: const Key('step_21_mode_even'),
                      title: 'Even Daily',
                      subtitle: 'Same targets every day',
                      mode: 'even',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildDistributionOption(
                      key: const Key('step_21_mode_shifted'),
                      title: 'Training Shifted',
                      subtitle: 'More carbs on training days',
                      mode: 'shifted',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Section E: Medical Disclaimer Informational Notice
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.sc.cardSurface,
                  borderRadius: AppRadii.lgBorderRadius,
                  border: Border.all(color: context.sc.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.health_and_safety_rounded,
                          color: context.sc.activeBlue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          LegalCopy.onboardingNoticeTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      LegalCopy.onboardingNoticeSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),

        // Pinned sticky bottom CTA bar: disclaimer checkbox + continue button guaranteed visible without scrolling
        SiqueFrostedChrome(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                toggled: _disclaimerAccepted,
                label: 'Accept metabolic estimate disclaimer',
                onTap: () {
                  AppHaptics.selectionClick();
                  setState(() => _disclaimerAccepted = !_disclaimerAccepted);
                },
                child: GestureDetector(
                  key: const Key('step_23_checkbox'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    AppHaptics.selectionClick();
                    setState(() => _disclaimerAccepted = !_disclaimerAccepted);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _disclaimerAccepted,
                          activeColor: context.sc.activeBlue,
                          onChanged: (val) {
                            AppHaptics.selectionClick();
                            setState(() => _disclaimerAccepted = val ?? false);
                          },
                        ),
                        Expanded(
                          child: Text(
                            LegalCopy.onboardingDisclaimerAgreement,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.sc.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: SiqueTonalCard(
                  key: const Key('onboarding_card_6_continue_btn'),
                  onTap:
                      (_disclaimerAccepted &&
                          (!_hasOverride || _customTdee != null))
                      ? () {
                          _notifyUpdate();
                          widget.onNext();
                        }
                      : null,
                  backgroundColor:
                      (_disclaimerAccepted &&
                          (!_hasOverride || _customTdee != null))
                      ? context.sc.buttonBackground
                      : context.sc.cardElevated,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      !_disclaimerAccepted
                          ? 'Acknowledge disclaimer to proceed'
                          : (_hasOverride && _customTdee == null)
                          ? 'Enter valid expenditure to proceed'
                          : 'Continue to save strategy',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color:
                            (_disclaimerAccepted &&
                                (!_hasOverride || _customTdee != null))
                            ? context.sc.buttonText
                            : context.sc.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubMetric({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildMacroCard({
    required String label,
    required double grams,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.sc.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${grams.round()}g',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistributionOption({
    required Key key,
    required String title,
    required String subtitle,
    required String mode,
  }) {
    final isSelected = _distributionMode == mode;
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '$title. $subtitle',
      child: GestureDetector(
        key: key,
        onTap: () {
          AppHaptics.selectionClick();
          setState(() => _distributionMode = mode);
          _notifyUpdate();
        },
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected
                ? context.sc.activeBlue.withValues(alpha: 0.15)
                : context.sc.cardSurface,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(
              color: isSelected ? context.sc.activeBlue : context.sc.cardBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: isSelected
                        ? context.sc.activeBlue
                        : context.sc.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? context.sc.activeBlue
                            : context.sc.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
