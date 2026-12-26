import 'package:flutter/material.dart';
import 'package:sique/domain/models/oil_modifier_display.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/strategy/strategy_preferences_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 5: Diet & Nutrition Preferences (Diet type, Indian staples, protein preference, oil default, allergies).
class Card05DietPreferences extends StatefulWidget {
  const Card05DietPreferences({
    super.key,
    required this.initialDietType,
    required this.initialStaple,
    required this.initialProteinPref,
    required this.initialOilDefault,
    this.initialAllergies = const {},
    this.currentWeightKg = 75.0,
    required this.onPreferencesChanged,
    this.onAllergiesChanged,
    required this.onNext,
  });

  final String initialDietType;
  final String initialStaple;
  final ProteinPreference initialProteinPref;
  final String initialOilDefault;
  final Set<String> initialAllergies;
  final double currentWeightKg;
  final void Function({
    required String dietType,
    required String staplePreference,
    required ProteinPreference proteinPreference,
    required String oilDefault,
  })
  onPreferencesChanged;
  final ValueChanged<Set<String>>? onAllergiesChanged;
  final VoidCallback onNext;

  @override
  State<Card05DietPreferences> createState() => _Card05DietPreferencesState();
}

class _Card05DietPreferencesState extends State<Card05DietPreferences> {
  late String _dietType;
  late String _staple;
  late ProteinPreference _proteinPref;
  late String _oilDefault;
  late Set<String> _allergies;

  @override
  void initState() {
    super.initState();
    _dietType = widget.initialDietType;
    _staple = widget.initialStaple;
    _proteinPref = widget.initialProteinPref;
    _oilDefault = OilModifierDisplay.canonicalSlugFromSetting(
      widget.initialOilDefault,
    );
    _allergies = Set<String>.from(widget.initialAllergies);
  }

  void _notifyUpdate() {
    widget.onPreferencesChanged(
      dietType: _dietType,
      staplePreference: _staple,
      proteinPreference: _proteinPref,
      oilDefault: _oilDefault,
    );
  }

  bool get _isVegan => _dietType == 'vegan';

  @override
  Widget build(BuildContext context) {
    final oilCopy = _isVegan
        ? 'Standard (1 tbsp oil, ~120 kcal)'
        : 'Standard (1 tbsp ghee/oil, ~120 kcal)';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              Text(
                'NUTRITION PREFERENCES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Diet, Staples & Protein',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tailors Indian staples, protein, and oil defaults.',
                style: TextStyle(fontSize: 14, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 18),

              // Section 1: Dietary Pattern
              Text(
                'Dietary Pattern',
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
                    child: _buildChoiceChip(
                      label: 'Pure Veg',
                      isSelected: _dietType == 'pure_veg',
                      onTap: () {
                        setState(() => _dietType = 'pure_veg');
                        _notifyUpdate();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Eggetarian',
                      isSelected: _dietType == 'eggetarian',
                      onTap: () {
                        setState(() => _dietType = 'eggetarian');
                        _notifyUpdate();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Non-Veg',
                      isSelected: _dietType == 'non_veg',
                      onTap: () {
                        setState(() => _dietType = 'non_veg');
                        _notifyUpdate();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Vegan',
                      isSelected: _dietType == 'vegan',
                      onTap: () {
                        setState(() => _dietType = 'vegan');
                        _notifyUpdate();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Section 2: Indian Carbohydrate Staples
              Text(
                'Primary Indian Staple',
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
                    child: _buildChoiceChip(
                      label: 'Balanced',
                      isSelected: _staple == 'balanced',
                      onTap: () {
                        setState(() => _staple = 'balanced');
                        _notifyUpdate();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Roti Primary',
                      isSelected: _staple == 'roti',
                      onTap: () {
                        setState(() => _staple = 'roti');
                        _notifyUpdate();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Rice Primary',
                      isSelected: _staple == 'rice',
                      onTap: () {
                        setState(() => _staple = 'rice');
                        _notifyUpdate();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Millets (Jowar/Ragi)',
                      isSelected: _staple == 'millet',
                      onTap: () {
                        setState(() => _staple = 'millet');
                        _notifyUpdate();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildChoiceChip(
                      label: 'Poha / Upma',
                      isSelected: _staple == 'poha_upma',
                      onTap: () {
                        setState(() => _staple = 'poha_upma');
                        _notifyUpdate();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Section 3: Protein Preference
              Text(
                'Protein Preference',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              _buildProteinOption(
                pref: ProteinPreference.moderate,
                title:
                    'Moderate Protein · ${(widget.currentWeightKg * ProteinPreference.moderate.gramsPerKg).round()}g/day',
                subtitle: '1.6 g/kg • Balanced daily health',
              ),
              const SizedBox(height: 8),
              _buildProteinOption(
                pref: ProteinPreference.high,
                title:
                    'High Protein · ${(widget.currentWeightKg * ProteinPreference.high.gramsPerKg).round()}g/day (Recommended)',
                subtitle: '2.0 g/kg • Muscle retention & recovery',
              ),
              const SizedBox(height: 8),
              _buildProteinOption(
                pref: ProteinPreference.extraHigh,
                title:
                    'Extra High Protein · ${(widget.currentWeightKg * ProteinPreference.extraHigh.gramsPerKg).round()}g/day',
                subtitle: '2.4 g/kg • High-satiety strength cut',
              ),
              const SizedBox(height: 18),

              // Section 4: Default Cooking Oil Modifier
              Text(
                'Default Cooking Oil Allocation',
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
                child: Column(
                  children: [
                    _buildOilRadio(
                      slug: 'standard',
                      title: oilCopy,
                      subtitle: 'Home-cooked meals',
                    ),
                    Divider(color: context.sc.cardBorder, height: 16),
                    _buildOilRadio(
                      slug: 'low',
                      title: 'Light (1 tsp, ~40 kcal)',
                      subtitle: 'Air-fried or spray',
                    ),
                    Divider(color: context.sc.cardBorder, height: 16),
                    _buildOilRadio(
                      slug: 'extra',
                      title: 'Heavy (2 tbsp, ~240 kcal)',
                      subtitle: 'Rich curries & restaurants',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Section 5: Allergies & Exclusions
              Text(
                'Allergies & Exclusions',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              AllergyFilterChips(
                selectedAllergies: _allergies,
                onChanged: (nextAllergies) {
                  setState(() => _allergies = nextAllergies);
                  widget.onAllergiesChanged?.call(nextAllergies);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),

        // Pinned sticky bottom CTA bar: guaranteed visible without scrolling
        SiqueFrostedChrome(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1-line macro preview strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: context.sc.cardElevated,
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(color: context.sc.cardBorder, width: 0.5),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Text(
                        'Protein: ${(widget.currentWeightKg * _proteinPref.gramsPerKg).round()}g/d',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.protein,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(color: context.sc.textMuted),
                      ),
                      Text(
                        'Staple: ${switch (_staple) {
                          'poha_upma' => 'Poha / Upma',
                          'roti' => 'Roti',
                          'rice' => 'Rice',
                          'idli_dosa' => 'Idli / Dosa',
                          _ => _staple.replaceAll('_', ' ').split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' '),
                        }}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.sc.carbs,
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(color: context.sc.textMuted),
                      ),
                      Text(
                        'Oil: ${switch (_oilDefault) {
                          'none' => 'None',
                          'low' => 'Light',
                          'standard' => 'Standard',
                          'extra' => 'Heavy',
                          _ => _oilDefault,
                        }}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.sc.fat,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: SiqueTonalCard(
                  key: const Key('onboarding_card_5_continue_btn'),
                  onTap: () {
                    _notifyUpdate();
                    widget.onNext();
                  },
                  backgroundColor: context.sc.buttonBackground,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Reveal your blueprint',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.sc.buttonText,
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

  Widget _buildChoiceChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          AppHaptics.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12),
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
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? context.sc.activeBlue
                  : context.sc.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProteinOption({
    required ProteinPreference pref,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _proteinPref == pref;

    return SiqueBouncy(
      haptic: SiqueHaptic.selection,
      onTap: () {
        setState(() => _proteinPref = pref);
        _notifyUpdate();
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? context.sc.protein.withValues(alpha: 0.12)
              : context.sc.cardSurface,
          borderRadius: AppRadii.lgBorderRadius,
          border: Border.all(
            color: isSelected ? context.sc.protein : context.sc.cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.egg_alt_rounded,
              color: isSelected ? context.sc.protein : context.sc.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? context.sc.protein
                          : context.sc.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.sc.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                color: context.sc.protein,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOilRadio({
    required String slug,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _oilDefault == slug;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      button: true,
      label: '$title. $subtitle',
      child: SiqueBouncy(
        scaleDown: 0.95,
        haptic: SiqueHaptic.selection,
        onTap: () {
          setState(() => _oilDefault = slug);
          _notifyUpdate();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          color: Colors.transparent,
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: isSelected
                    ? context.sc.activeBlue
                    : context.sc.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? context.sc.textPrimary
                            : context.sc.textSecondary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.sc.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
