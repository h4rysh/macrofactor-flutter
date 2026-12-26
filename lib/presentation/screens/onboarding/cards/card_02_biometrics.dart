import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 2: Biometrics (Sex, DOB via date picker, Height, Weight with metric/imperial toggle).
class Card02Biometrics extends StatefulWidget {
  const Card02Biometrics({
    super.key,
    required this.initialIsMale,
    required this.initialAge,
    required this.initialHeightCm,
    required this.initialWeightKg,
    required this.onBiometricsChanged,
    required this.onNext,
    this.onUseImperialChanged,
  });

  final bool initialIsMale;
  final int initialAge;
  final double initialHeightCm;
  final double initialWeightKg;
  final void Function({
    required bool isMale,
    required int age,
    required double heightCm,
    required double weightKg,
  })
  onBiometricsChanged;
  final VoidCallback onNext;
  final ValueChanged<bool>? onUseImperialChanged;

  @override
  State<Card02Biometrics> createState() => _Card02BiometricsState();
}

class _Card02BiometricsState extends State<Card02Biometrics> {
  late bool _isMale;
  late int _age;
  late double _heightCm;
  late double _weightKg;

  late DateTime _dob;
  bool _heightInCm = true;
  bool _weightInKg = true;

  late TextEditingController _heightController;
  late TextEditingController _weightController;
  late TextEditingController _feetController;
  late TextEditingController _inchesController;

  @override
  void initState() {
    super.initState();
    _isMale = widget.initialIsMale;
    _age = widget.initialAge;
    _heightCm = widget.initialHeightCm;
    _weightKg = widget.initialWeightKg;

    final now = clock.now();
    _dob = DateTime(now.year - _age, now.month, now.day);

    _heightController = TextEditingController(
      text: _heightCm.toStringAsFixed(0),
    );
    _weightController = TextEditingController(
      text: _weightKg.toStringAsFixed(1),
    );

    final imperial = UnitFormatter.cmToRoundedFeetInches(_heightCm);
    _feetController = TextEditingController(text: imperial.feet.toString());
    _inchesController = TextEditingController(text: imperial.inches.toString());
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _feetController.dispose();
    _inchesController.dispose();
    super.dispose();
  }

  int _calculateAgeFromDob(DateTime dob) {
    final now = clock.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  void _notifyUpdate() {
    widget.onBiometricsChanged(
      isMale: _isMale,
      age: _age,
      heightCm: _heightCm,
      weightKg: _weightKg,
    );
  }

  Future<void> _pickDob() async {
    final now = clock.now();
    final maxDob = DateTime(now.year - 13, now.month, now.day);
    final safeInitial = _dob.isAfter(maxDob) ? maxDob : _dob;
    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: DateTime(1920),
      lastDate: maxDob,
      builder: (context, child) {
        final baseTheme = Theme.of(context);
        return Theme(
          data: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: context.sc.accent,
              surface: context.sc.cardSurface,
              onSurface: context.sc.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;
    setState(() {
      _dob = picked;
      _age = _calculateAgeFromDob(picked);
    });
    _notifyUpdate();
  }

  bool get _isAdult => _age >= 18;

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
                'BIOMETRIC PROFILE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your Physical Foundation',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Used to estimate your resting burn.',
                style: TextStyle(fontSize: 14, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 18),

              // Section A: Biological Sex
              Text(
                'Biological Sex',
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
                    child: _buildSexChip(
                      label: 'Male',
                      isMaleOption: true,
                      key: const Key('card_02_sex_male'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildSexChip(
                      label: 'Female',
                      isMaleOption: false,
                      key: const Key('card_02_sex_female'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Section B: Date of Birth & Age (with 18+ guardrail)
              Text(
                'Date of Birth & Age',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.sc.cardSurface,
                  borderRadius: AppRadii.lgBorderRadius,
                  border: Border.all(color: context.sc.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$_age years old',
                            key: const Key('step_03_age_display'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.sc.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('dd/MM/yyyy').format(_dob),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      key: const Key('card_02_dob_picker_btn'),
                      onPressed: _pickDob,
                      icon: const Icon(Icons.calendar_today_rounded, size: 14),
                      label: const Text('Change Date'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.sc.activeBlue,
                        side: BorderSide(color: context.sc.cardBorder),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadii.mdBorderRadius,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Adult 18+ Lock Banner
              if (!_isAdult) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('step_03_age_guardrail_banner'),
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
                        Icons.shield_outlined,
                        color: context.sc.calories,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sique is designed for adults 18 and older.',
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
              const SizedBox(height: 18),

              // Section C: Height (Metric / Imperial Toggle)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Height',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textSecondary,
                    ),
                  ),
                  _buildUnitToggle(
                    isFirst: _heightInCm,
                    firstLabel: 'cm',
                    secondLabel: 'ft/in',
                    firstKey: const Key('step_04_unit_toggle_cm'),
                    secondKey: const Key('step_04_unit_toggle_ft'),
                    onToggle: (first) {
                      setState(() {
                        _heightInCm = first;
                        if (first) {
                          _heightController.text = _heightCm.toStringAsFixed(0);
                        } else {
                          final imperial = UnitFormatter.cmToRoundedFeetInches(
                            _heightCm,
                          );
                          _feetController.text = imperial.feet.toString();
                          _inchesController.text = imperial.inches.toString();
                        }
                      });
                      widget.onUseImperialChanged?.call(!first);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildHeightInput(),
              const SizedBox(height: 18),

              // Section D: Current Weight (Metric / Imperial Toggle)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Current Weight',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textSecondary,
                    ),
                  ),
                  _buildUnitToggle(
                    isFirst: _weightInKg,
                    firstLabel: 'kg',
                    secondLabel: 'lb',
                    firstKey: const Key('step_05_unit_toggle_kg'),
                    secondKey: const Key('step_05_unit_toggle_lb'),
                    onToggle: (first) {
                      setState(() {
                        _weightInKg = first;
                        final disp = first
                            ? _weightKg
                            : UnitFormatter.kgToLbs(_weightKg);
                        _weightController.text = disp.toStringAsFixed(1);
                      });
                      widget.onUseImperialChanged?.call(!first);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildWeightInput(),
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
              key: const Key('onboarding_card_2_continue_btn'),
              onTap: _isAdult
                  ? () {
                      _notifyUpdate();
                      widget.onNext();
                    }
                  : null,
              backgroundColor: _isAdult
                  ? context.sc.buttonBackground
                  : context.sc.cardElevated,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  _isAdult ? 'Continue to pacing' : 'Age 18+ Required',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _isAdult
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

  Widget _buildSexChip({
    required String label,
    required bool isMaleOption,
    required Key key,
  }) {
    final isSelected = _isMale == isMaleOption;
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: label,
      child: GestureDetector(
        key: key,
        onTap: () {
          AppHaptics.selectionClick();
          setState(() => _isMale = isMaleOption);
          _notifyUpdate();
        },
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? context.sc.activeBlue.withValues(alpha: 0.15)
                : context.sc.cardSurface,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(
              color: isSelected ? context.sc.activeBlue : context.sc.cardBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isMaleOption ? Icons.male_rounded : Icons.female_rounded,
                size: 20,
                color: isSelected
                    ? context.sc.activeBlue
                    : context.sc.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? context.sc.activeBlue
                      : context.sc.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnitToggle({
    required bool isFirst,
    required String firstLabel,
    required String secondLabel,
    required Key firstKey,
    required Key secondKey,
    required ValueChanged<bool> onToggle,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.sc.cardBorder, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            key: firstKey,
            onTap: () {
              AppHaptics.selectionClick();
              onToggle(true);
            },
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isFirst ? context.sc.activeBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                firstLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isFirst
                      ? context.sc.buttonForeground
                      : context.sc.textSecondary,
                ),
              ),
            ),
          ),
          GestureDetector(
            key: secondKey,
            onTap: () {
              AppHaptics.selectionClick();
              onToggle(false);
            },
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: !isFirst ? context.sc.activeBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                secondLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: !isFirst
                      ? context.sc.buttonForeground
                      : context.sc.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeightInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: _heightInCm
          ? Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('step_04_height_input'),
                    controller: _heightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: false,
                    ),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(5),
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*[\.,]?\d{0,1}'),
                      ),
                    ],
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: '175',
                    ),
                    onChanged: (val) {
                      final parsed = double.tryParse(val.replaceAll(',', '.'));
                      if (parsed != null && parsed >= 100 && parsed <= 250) {
                        _heightCm = parsed;
                        _notifyUpdate();
                      }
                    },
                  ),
                ),
                Text(
                  'cm',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textSecondary,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('step_04_feet_input'),
                    controller: _feetController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(1),
                    ],
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: '5',
                    ),
                    onChanged: (val) => _updateHeightFromFtIn(),
                  ),
                ),
                Text(
                  'ft',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textSecondary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    key: const Key('step_04_inches_input'),
                    controller: _inchesController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: '9',
                    ),
                    onChanged: (val) => _updateHeightFromFtIn(),
                  ),
                ),
                Text(
                  'in',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textSecondary,
                  ),
                ),
              ],
            ),
    );
  }

  void _updateHeightFromFtIn() {
    final ft =
        double.tryParse(_feetController.text.replaceAll(',', '.')) ?? 5.0;
    final inch =
        double.tryParse(_inchesController.text.replaceAll(',', '.')) ?? 0.0;
    final totalInches = (ft * 12.0) + inch;
    final cm = (totalInches * 2.54).clamp(100.0, 250.0);
    setState(() => _heightCm = cm);
    _notifyUpdate();
  }

  Widget _buildWeightInput() {
    final displayWeight = _weightInKg
        ? _weightKg
        : UnitFormatter.kgToLbs(_weightKg).roundToDouble();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('step_05_weight_input'),
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(6),
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*[\.,]?\d{0,1}'),
                    ),
                  ],
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: '75.0',
                  ),
                  onChanged: (val) {
                    final parsed = double.tryParse(val.replaceAll(',', '.'));
                    final minDisp = _weightInKg ? 30.0 : 66.0;
                    final maxDisp = _weightInKg ? 300.0 : 660.0;
                    if (parsed != null &&
                        parsed >= minDisp &&
                        parsed <= maxDisp) {
                      setState(() {
                        _weightKg = _weightInKg
                            ? parsed
                            : UnitFormatter.lbsToKg(parsed);
                      });
                      _notifyUpdate();
                    }
                  },
                ),
              ),
              Text(
                _weightInKg ? 'kg' : 'lb',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('step_05_weight_slider'),
            value: displayWeight.clamp(
              _weightInKg ? 35.0 : 80.0,
              _weightInKg ? 180.0 : 400.0,
            ),
            min: _weightInKg ? 35.0 : 80.0,
            max: _weightInKg ? 180.0 : 400.0,
            activeColor: context.sc.activeBlue,
            inactiveColor: context.sc.cardBorder,
            onChanged: (newVal) {
              if ((newVal - displayWeight).abs() >= 0.5) {
                AppHaptics.detent();
              }
              setState(() {
                _weightKg = _weightInKg
                    ? newVal
                    : UnitFormatter.lbsToKg(newVal);
                _weightController.text = newVal.toStringAsFixed(1);
              });
              _notifyUpdate();
            },
          ),
        ],
      ),
    );
  }
}
