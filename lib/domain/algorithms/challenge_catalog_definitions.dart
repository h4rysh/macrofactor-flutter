import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Declarative catalog of 57 weekly challenge templates (24 nutrient_gap,
/// 21 habit, 12 wildcard).
class ChallengeCatalogDefinitions {
  const ChallengeCatalogDefinitions._();

  /// Nutrients permanently excluded from food-prescription challenges.
  static const Set<int> blacklistedNutrientIds = {
    4, // Sodium (upper-limit bloat signal)
    6, // Vitamin D (sunlight/supplementation)
    25, // Iodine (iodized salt/fortification)
    30, // Omega-6 (LA)
    31, // Saturated Fat
    32, // Cholesterol
  };

  /// Nutrients never prescribed via food challenges in vegan diets.
  static const Set<int> noVeganNutrientIds = {
    7, // Vitamin B12
  };

  /// Nutrients restricted strictly to fish-eating diets (`non_veg`, `standard`).
  static const Set<int> fishOnlyNutrientIds = {
    28, // Omega-3 (EPA)
    29, // Omega-3 (DHA)
  };

  static const ChallengeDataNeeds _microNeeds = ChallengeDataNeeds(
    minLoggedDays: 3,
    minMicroCoverageRatio: 0.60,
  );

  static const ChallengeDataNeeds _foodLog3dNeeds = ChallengeDataNeeds(
    minLoggedDays: 3,
  );

  static ChallengeTemplateSpec _nutrientTemplate({
    required String id,
    required String nutrientLabel,
    required String titleTemplate,
    String? descriptionTemplate,
    required int nutrientId,
    int? secondaryNutrientId,
    Set<String> eligibleDiets = ChallengeTemplateSpec.allCanonicalDiets,
    int defaultDays = 4,
    int minDays = 3,
    int maxDays = 6,
  }) {
    return ChallengeTemplateSpec(
      id: id,
      family: ChallengeFamily.nutrientGap,
      titleTemplate: titleTemplate,
      descriptionTemplate: descriptionTemplate ??
          'Hit $nutrientLabel >= 80% RDA ({threshold}) or log {hintServings} on {n} days.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'nutrient_rda',
      signalGroup: 'nutrient_$nutrientId',
      nutrientId: nutrientId,
      secondaryNutrientId: secondaryNutrientId,
      params: {
        'nutrientLabel': nutrientLabel,
        'rdaThresholdPct': 80.0,
        'defaultDays': defaultDays,
        'minDays': minDays,
        'maxDays': maxDays,
      },
      dataNeeds: _microNeeds,
      eligibleDiets: eligibleDiets,
      legacyChallengeType: ChallengeType.micronutrientFix,
    );
  }

  /// Complete declarative catalog of 57 challenge templates.
  static final List<ChallengeTemplateSpec> all = List.unmodifiable([
    // =========================================================================
    // A. Nutrient Gap Family (24 Templates)
    // =========================================================================
    _nutrientTemplate(
      id: 'ng_iron',
      nutrientLabel: 'Iron',
      titleTemplate: 'Close Iron Gap ({n}d)',
      nutrientId: 1,
    ),
    _nutrientTemplate(
      id: 'ng_calcium',
      nutrientLabel: 'Calcium',
      titleTemplate: 'Close Calcium Gap ({n}d)',
      nutrientId: 2,
    ),
    _nutrientTemplate(
      id: 'ng_potassium',
      nutrientLabel: 'Potassium',
      titleTemplate: 'Boost Potassium Intake ({n}d)',
      nutrientId: 3,
      defaultDays: 5,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_c',
      nutrientLabel: 'Vitamin C',
      titleTemplate: 'Vitamin C Produce Boost ({n}d)',
      nutrientId: 5,
      defaultDays: 5,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_b12',
      nutrientLabel: 'Vitamin B12',
      titleTemplate: 'Close Vitamin B12 Gap ({n}d)',
      nutrientId: 7,
      eligibleDiets: ChallengeTemplateSpec.b12FoodEligibleDiets,
    ),
    _nutrientTemplate(
      id: 'ng_magnesium',
      nutrientLabel: 'Magnesium',
      titleTemplate: 'Magnesium Mineral Fix ({n}d)',
      nutrientId: 8,
    ),
    _nutrientTemplate(
      id: 'ng_zinc',
      nutrientLabel: 'Zinc',
      titleTemplate: 'Close Zinc Gap ({n}d)',
      nutrientId: 9,
    ),
    _nutrientTemplate(
      id: 'ng_folate',
      nutrientLabel: 'Folate (B9)',
      titleTemplate: 'Folate (B9) Greens Boost ({n}d)',
      nutrientId: 10,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_a',
      nutrientLabel: 'Vitamin A',
      titleTemplate: 'Close Vitamin A Gap ({n}d)',
      nutrientId: 11,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_e',
      nutrientLabel: 'Vitamin E',
      titleTemplate: 'Vitamin E Recovery Intake ({n}d)',
      nutrientId: 12,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_k',
      nutrientLabel: 'Vitamin K',
      titleTemplate: 'Vitamin K Leafy Greens ({n}d)',
      nutrientId: 13,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_b1',
      nutrientLabel: 'Thiamine (B1)',
      titleTemplate: 'Thiamine (B1) Whole-Food Fix ({n}d)',
      nutrientId: 14,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_b2',
      nutrientLabel: 'Riboflavin (B2)',
      titleTemplate: 'Riboflavin (B2) Fix ({n}d)',
      nutrientId: 15,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_b3',
      nutrientLabel: 'Niacin (B3)',
      titleTemplate: 'Niacin (B3) Support ({n}d)',
      nutrientId: 16,
    ),
    _nutrientTemplate(
      id: 'ng_vitamin_b6',
      nutrientLabel: 'Vitamin B6',
      titleTemplate: 'Vitamin B6 Fix ({n}d)',
      nutrientId: 18,
    ),
    _nutrientTemplate(
      id: 'ng_choline',
      nutrientLabel: 'Choline',
      titleTemplate: 'Close Choline Gap ({n}d)',
      nutrientId: 20,
    ),
    _nutrientTemplate(
      id: 'ng_phosphorus',
      nutrientLabel: 'Phosphorus',
      titleTemplate: 'Phosphorus Density Fix ({n}d)',
      nutrientId: 21,
    ),
    _nutrientTemplate(
      id: 'ng_copper',
      nutrientLabel: 'Copper',
      titleTemplate: 'Copper Trace Mineral Fix ({n}d)',
      nutrientId: 22,
    ),
    _nutrientTemplate(
      id: 'ng_manganese',
      nutrientLabel: 'Manganese',
      titleTemplate: 'Manganese Whole-Grain Fix ({n}d)',
      nutrientId: 23,
    ),
    _nutrientTemplate(
      id: 'ng_selenium',
      nutrientLabel: 'Selenium',
      titleTemplate: 'Close Selenium Gap ({n}d)',
      nutrientId: 24,
    ),
    _nutrientTemplate(
      id: 'ng_omega3_ala',
      nutrientLabel: 'Omega-3 (ALA)',
      titleTemplate: 'Plant Omega-3 (ALA) Fix ({n}d)',
      nutrientId: 27,
      defaultDays: 5,
    ),
    _nutrientTemplate(
      id: 'ng_omega3_epabha',
      nutrientLabel: 'Omega-3 (EPA/DHA)',
      titleTemplate: 'Marine Omega-3 (EPA/DHA) ({n}d)',
      nutrientId: 28,
      secondaryNutrientId: 29,
      eligibleDiets: ChallengeTemplateSpec.fishEatingDiets,
      defaultDays: 2,
      minDays: 2,
      maxDays: 3,
    ),
    _nutrientTemplate(
      id: 'ng_essential_aminos',
      nutrientLabel: 'Leucine & Lysine',
      titleTemplate: 'Leucine & Lysine Floor ({n}d)',
      nutrientId: 33,
      secondaryNutrientId: 36,
    ),
    const ChallengeTemplateSpec(
      id: 'ng_protein_shortfall_food',
      family: ChallengeFamily.nutrientGap,
      titleTemplate: 'Protein Gap Food Boost ({n}d)',
      descriptionTemplate:
          'Reach {target}g+ daily protein or add {hintServings} on {n} days.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'protein_food_gap',
      signalGroup: 'protein',
      params: {
        'nutrientLabel': 'Protein',
        'proteinFloorPct': 0.85,
        'defaultDays': 4,
        'minDays': 3,
        'maxDays': 6,
      },
      dataNeeds: ChallengeDataNeeds(
        minLoggedDays: 3,
        minProteinDeficitRatio: 0.15,
      ),
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),

    // =========================================================================
    // B. Habit & Macro Family (21 Templates)
    // =========================================================================
    const ChallengeTemplateSpec(
      id: 'hab_protein_anchor',
      family: ChallengeFamily.habit,
      titleTemplate: 'Protein Anchor ({target}g/day)',
      descriptionTemplate:
          'Hit your daily protein target of {target}g on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'protein_g',
      signalGroup: 'protein',
      params: {'defaultDays': 4, 'minDays': 3, 'maxDays': 6},
      dataNeeds: _foodLog3dNeeds,
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_protein_volume',
      family: ChallengeFamily.habit,
      titleTemplate: 'Hit {total}g+ Total Protein',
      descriptionTemplate:
          'Last week averaged {avg}g/day vs {target}g goal. Cumulative weekly protein target.',
      ruleKind: ChallengeRuleKind.weeklyTotal,
      metric: 'total_protein_g',
      signalGroup: 'protein',
      params: {'minWeeklyG': 250.0, 'maxWeeklyG': 2000.0},
      dataNeeds: _foodLog3dNeeds,
      unit: 'g',
      legacyChallengeType: ChallengeType.proteinVolume,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_fiber_staircase',
      family: ChallengeFamily.habit,
      titleTemplate: 'Reach {g}g+ Fiber ({n}d)',
      descriptionTemplate:
          'Last week averaged {avg}g fiber. Reach {g}g+ dietary fiber on {n} days.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'fiber_g',
      signalGroup: 'fiber',
      params: {'minG': 18, 'maxG': 30, 'defaultDays': 4},
      dataNeeds: _foodLog3dNeeds,
      legacyChallengeType: ChallengeType.fiberBuilder,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_produce_booster',
      family: ChallengeFamily.habit,
      titleTemplate: 'Produce on {n} Days',
      descriptionTemplate:
          'Log 2+ servings of fruits or vegetables on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'produce_servings',
      signalGroup: 'produce',
      params: {'minServings': 2, 'defaultDays': 5},
      dataNeeds: _foodLog3dNeeds,
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_weigh_in_cadence',
      family: ChallengeFamily.habit,
      titleTemplate: '{n} Morning Weigh-Ins',
      descriptionTemplate:
          'Log {n} morning weigh-ins this week to keep your expenditure trend steady.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'weigh_in',
      signalGroup: 'scale',
      params: {'defaultDays': 4, 'minDays': 3, 'maxDays': 6},
      dataNeeds: ChallengeDataNeeds(requiresScaleLogs: true),
      week1Anchor: true,
      legacyChallengeType: ChallengeType.scaleCadence,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_training_consistency',
      family: ChallengeFamily.habit,
      titleTemplate: '{n} Workouts (>=20 min)',
      descriptionTemplate:
          'Complete {n} planned workouts of 20+ minutes this week.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'workout_session_20m',
      signalGroup: 'training',
      params: {'minCount': 2, 'maxCount': 6},
      dataNeeds: ChallengeDataNeeds(requiresWorkoutSchedule: true),
      unit: 'sessions',
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_night_cap_tamer',
      family: ChallengeFamily.habit,
      titleTemplate: 'Kitchen Closed After 9 PM',
      descriptionTemplate:
          'Keep {n} evenings clear of late-night snacks after 9:00 PM.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'no_late_snack_21h',
      signalGroup: 'evening',
      params: {
        'defaultDays': 5,
        'minDays': 3,
        'maxDays': 6,
        'cutoffHour': 21.0
      },
      dataNeeds: ChallengeDataNeeds(
        minLoggedDays: 3,
        requiresTimestamps: true,
        minLateNightSnackDays: 2,
      ),
      unit: 'nights',
      legacyChallengeType: ChallengeType.nightCapTamer,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_waist_checkin',
      family: ChallengeFamily.habit,
      titleTemplate: '30-Sec Waist Check-In',
      descriptionTemplate:
          'Log 1 waist measurement this week to track body composition trends.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'waist_measurement',
      signalGroup: 'measurement',
      params: {'fixedCount': 1},
      dataNeeds: ChallengeDataNeeds(minDaysSinceWaistLog: 7),
      unit: 'log',
      legacyChallengeType: ChallengeType.recompMeasure,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_calorie_window',
      family: ChallengeFamily.habit,
      titleTemplate: 'Calorie Window (+/-7%)',
      descriptionTemplate:
          'Land within +/-7% of your {target} kcal target on {n} complete days.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'calorie_window_7pct',
      signalGroup: 'calorie_adherence',
      params: {'tolerancePct': 7.0, 'defaultDays': 4},
      dataNeeds: _foodLog3dNeeds,
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_complete_day_logging',
      family: ChallengeFamily.habit,
      titleTemplate: 'Complete-Day Logging ({n}d)',
      descriptionTemplate:
          'Log every meal on {n} complete days this week for reliable estimates.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'complete_day',
      signalGroup: 'logging',
      params: {'defaultDays': 4, 'minDays': 3, 'maxDays': 6},
      week1Anchor: true,
      legacyChallengeType: ChallengeType.scaleCadence,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_logging_streak',
      family: ChallengeFamily.habit,
      titleTemplate: 'Steady Logging Streak ({n}d)',
      descriptionTemplate:
          'Log food on {n} consecutive days this week to build momentum.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'consecutive_logged_days',
      signalGroup: 'logging',
      params: {'defaultDays': 4, 'minDays': 3, 'maxDays': 6},
      week1Anchor: true,
      legacyChallengeType: ChallengeType.scaleCadence,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_protein_every_meal',
      family: ChallengeFamily.habit,
      titleTemplate: 'Protein at Every Meal ({n}d)',
      descriptionTemplate:
          'Include 20g+ protein in at least 3 meals on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'meals_20g_protein',
      signalGroup: 'protein_distribution',
      params: {'mealsPerDay': 3, 'gramsPerMeal': 20.0, 'defaultDays': 4},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 3, requiresTimestamps: true),
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_protein_first_breakfast',
      family: ChallengeFamily.habit,
      titleTemplate: 'Protein-First Breakfast ({n}d)',
      descriptionTemplate:
          'Log at least 25g protein before 11:00 AM on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'protein_before_11h',
      signalGroup: 'protein_timing',
      params: {'gramsThreshold': 25.0, 'cutoffHour': 11, 'defaultDays': 4},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 3, requiresTimestamps: true),
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_vegetable_variety',
      family: ChallengeFamily.habit,
      titleTemplate: 'Vegetable Variety ({n} kinds)',
      descriptionTemplate:
          'Log at least {n} distinct vegetables across the week.',
      ruleKind: ChallengeRuleKind.distinctCount,
      metric: 'distinct_vegetables',
      signalGroup: 'produce_variety',
      params: {'defaultCount': 5, 'minCount': 3, 'maxCount': 7},
      dataNeeds: _foodLog3dNeeds,
      unit: 'kinds',
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_fruit_variety',
      family: ChallengeFamily.habit,
      titleTemplate: 'Fruit Variety ({n} kinds)',
      descriptionTemplate:
          'Log at least {n} different whole fruits across the week.',
      ruleKind: ChallengeRuleKind.distinctCount,
      metric: 'distinct_fruits',
      signalGroup: 'produce_variety',
      params: {'defaultCount': 3, 'minCount': 2, 'maxCount': 5},
      dataNeeds: _foodLog3dNeeds,
      unit: 'kinds',
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_fiber_every_meal',
      family: ChallengeFamily.habit,
      titleTemplate: 'Fiber With Every Meal ({n}d)',
      descriptionTemplate:
          'Include 6g+ fiber in at least 3 meals on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'meals_6g_fiber',
      signalGroup: 'fiber_distribution',
      params: {'mealsPerDay': 3, 'gramsPerMeal': 6.0, 'defaultDays': 4},
      dataNeeds: _foodLog3dNeeds,
      legacyChallengeType: ChallengeType.fiberBuilder,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_home_style_oil_week',
      family: ChallengeFamily.habit,
      titleTemplate: 'Homestyle Oil Consistency ({n}d)',
      descriptionTemplate:
          'Keep logged meals at homestyle or no-extra oil on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'homestyle_oil_day',
      signalGroup: 'oil',
      params: {'defaultDays': 5},
      dataNeeds:
          ChallengeDataNeeds(minLoggedDays: 3, requiresOilModifier: true),
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_steady_weekend',
      family: ChallengeFamily.habit,
      titleTemplate: 'Steady Weekend Pace',
      descriptionTemplate:
          'Keep Friday-Sunday intake within +/-10% of your Monday-Thursday average.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'weekend_within_10pct',
      signalGroup: 'weekend_pacing',
      params: {'fixedDays': 3, 'tolerancePct': 10.0},
      dataNeeds: ChallengeDataNeeds(
        minLoggedDays: 5,
        minWeekendOvershootPct: 15.0,
      ),
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_steps_streak',
      family: ChallengeFamily.habit,
      titleTemplate: 'Daily Steps Streak ({steps})',
      descriptionTemplate: 'Reach {steps} daily steps on {n} days this week.',
      ruleKind: ChallengeRuleKind.daysHit,
      metric: 'daily_steps',
      signalGroup: 'steps',
      params: {'maxSteps': 10000, 'defaultDays': 4},
      dataNeeds: ChallengeDataNeeds(minStepDays7d: 5),
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_workout_log_streak',
      family: ChallengeFamily.habit,
      titleTemplate: 'Active Movement Days ({n}d)',
      descriptionTemplate:
          'Log an intentional movement or training session on {n} distinct days.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'distinct_workout_days',
      signalGroup: 'training_days',
      params: {'minCount': 2, 'maxCount': 6},
      dataNeeds: ChallengeDataNeeds(requiresWorkoutLogs: true),
      unit: 'days',
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'hab_full_measurement_day',
      family: ChallengeFamily.habit,
      titleTemplate: 'Full Body Check-In',
      descriptionTemplate:
          'Log all 6 body circumferences once this week for your monthly snapshot.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'full_body_measurement',
      signalGroup: 'measurement_full',
      params: {'fixedCount': 1},
      dataNeeds: ChallengeDataNeeds(minDaysSinceFullMeasurement: 30),
      unit: 'log',
      legacyChallengeType: ChallengeType.recompMeasure,
    ),

    // =========================================================================
    // C. Wildcard Family (12 Templates — Single-Day Window)
    // =========================================================================
    const ChallengeTemplateSpec(
      id: 'wc_zero_added_oil_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Zero Added Oil Clean Day',
      descriptionTemplate:
          'Log 1 complete day (>=700 kcal) with zero added oil across all meals.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'zero_added_oil_day',
      signalGroup: 'wildcard_oil',
      wildcardSubtype: 'oil_clean',
      params: {'minKcal': 700.0},
      dataNeeds:
          ChallengeDataNeeds(minLoggedDays: 1, requiresOilModifier: true),
      unit: 'day',
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_protein_surge_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Protein Surge Day (125% P)',
      descriptionTemplate:
          'Reach 125% of your daily protein target ({target}g) on any 1 day.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'protein_125pct_day',
      signalGroup: 'wildcard_protein',
      wildcardSubtype: 'protein_surge',
      params: {'multiplier': 1.25},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 1),
      unit: 'day',
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_whole_food_fiber_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Whole-Food 30g Fiber Day',
      descriptionTemplate:
          'Reach 30g+ dietary fiber from whole foods on any 1 day this week.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'fiber_30g_day',
      signalGroup: 'wildcard_fiber',
      wildcardSubtype: 'fiber_day',
      params: {'fiberG': 30.0},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 1),
      unit: 'day',
      legacyChallengeType: ChallengeType.fiberBuilder,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_perfect_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Precision Target Day',
      descriptionTemplate:
          'Hit +/-5% calories, >=100% protein, and >=25g fiber on any 1 day.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'precision_day',
      signalGroup: 'wildcard_precision',
      wildcardSubtype: 'precision',
      params: {'kcalTolPct': 5.0, 'minProteinPct': 100.0, 'minFiberG': 25.0},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 1),
      unit: 'day',
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_rainbow_plate_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Rainbow Plate Day (5+ Produce)',
      descriptionTemplate:
          'Include 5 different fruits or vegetables on any 1 day this week.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'rainbow_produce_5',
      signalGroup: 'wildcard_produce',
      wildcardSubtype: 'rainbow',
      params: {'minDistinctProduce': 5},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 1),
      unit: 'day',
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_try_new_vegetable_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Try a New Vegetable',
      descriptionTemplate:
          'Log any fresh vegetable you have not logged in the past 30 days.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'novel_vegetable_30d',
      signalGroup: 'wildcard_novelty',
      wildcardSubtype: 'novel_veg',
      week1Anchor: true,
      unit: 'day',
      legacyChallengeType: ChallengeType.produceBooster,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_step_burst_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Step Burst Day ({steps})',
      descriptionTemplate: 'Reach {steps} steps on any single day this week.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'step_burst_day',
      signalGroup: 'wildcard_steps',
      wildcardSubtype: 'steps',
      params: {'maxSteps': 12000},
      dataNeeds: ChallengeDataNeeds(minStepDays7d: 5),
      eligibleGoals: {GoalType.fatLoss},
      unit: 'day',
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_spike_800_kcal_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: '800 kcal Spike Day',
      descriptionTemplate:
          'One planned 250-800 kcal high-protein day (>=50g protein); other days stay untouched.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'spike_800_kcal_day',
      signalGroup: 'wildcard_spike',
      wildcardSubtype: 'spike_800',
      params: {'minKcal': 250.0, 'maxKcal': 800.0, 'minProteinG': 50.0},
      eligibleGoals: {GoalType.fatLoss},
      isExtreme: true,
      unit: 'day',
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_clean_fast_20h_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: '20h Clean Fast Day',
      descriptionTemplate:
          'Complete one intentional 20-hour fast session this week.',
      ruleKind: ChallengeRuleKind.eventCount,
      metric: 'fast_20h_completed',
      signalGroup: 'wildcard_fast',
      wildcardSubtype: 'fast_20h',
      params: {'minHours': 20.0},
      eligibleGoals: {GoalType.fatLoss},
      isExtreme: true,
      unit: 'fast',
      legacyChallengeType: ChallengeType.nightCapTamer,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_workout_carb_refuel_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Workout Carb Refuel Day',
      descriptionTemplate:
          'Fuel >={kcalTarget} kcal (115% target) on a scheduled training day.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'workout_carb_refuel_day',
      signalGroup: 'wildcard_refuel',
      wildcardSubtype: 'refuel',
      params: {'kcalMultiplier': 1.15},
      dataNeeds: ChallengeDataNeeds(requiresWorkoutSchedule: true),
      eligibleGoals: {GoalType.maintenance, GoalType.muscleGain},
      unit: 'day',
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_steps_10k_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: '10k Recovery Walk Day',
      descriptionTemplate:
          'Reach 10,000 steps on any single recovery day this week.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'steps_10k_day',
      signalGroup: 'wildcard_steps',
      wildcardSubtype: 'steps',
      params: {'stepsTarget': 10000},
      dataNeeds: ChallengeDataNeeds(minStepDays7d: 5),
      eligibleGoals: {GoalType.maintenance, GoalType.muscleGain},
      unit: 'day',
      legacyChallengeType: ChallengeType.trainingConsistency,
    ),
    const ChallengeTemplateSpec(
      id: 'wc_protein_first_feast_day',
      family: ChallengeFamily.wildcard,
      titleTemplate: 'Protein-First Surplus Day',
      descriptionTemplate:
          'Hit >={firstMealProteinG}g protein in your first meal and >={target}g daily protein on 1 day.',
      ruleKind: ChallengeRuleKind.singleDay,
      metric: 'protein_first_feast_day',
      signalGroup: 'wildcard_protein_feast',
      wildcardSubtype: 'protein_surge',
      params: {'firstMealProteinG': 30.0, 'dailyMultiplier': 1.25},
      dataNeeds: ChallengeDataNeeds(minLoggedDays: 1, requiresTimestamps: true),
      eligibleGoals: {GoalType.muscleGain},
      unit: 'day',
      legacyChallengeType: ChallengeType.proteinAnchor,
    ),
  ]);

  static final Map<String, ChallengeTemplateSpec> _byId = {
    for (final spec in all) spec.id: spec,
  };

  /// Looks up a template spec by [id], or returns `null`.
  static ChallengeTemplateSpec? byId(String? id) {
    if (id == null) return null;
    return _byId[id];
  }

  /// Returns all templates eligible for [goal] and [dietType].
  static List<ChallengeTemplateSpec> eligibleFor(
    GoalType goal,
    String dietType, {
    bool includeExtreme = true,
  }) {
    return all
        .where(
          (spec) =>
              spec.isEligibleFor(goal, dietType) &&
              (includeExtreme || !spec.isExtreme),
        )
        .toList(growable: false);
  }
}
