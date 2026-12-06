import 'package:flutter/foundation.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Top-level family for a weekly challenge template.
enum ChallengeFamily {
  nutrientGap('nutrient_gap'),
  habit('habit'),
  wildcard('wildcard');

  const ChallengeFamily(this.wireName);
  final String wireName;
}

/// Evaluation rule kind executed automatically against SQLite logs.
enum ChallengeRuleKind {
  daysHit('days_hit'),
  weeklyTotal('weekly_total'),
  singleDay('single_day'),
  distinctCount('distinct_count'),
  eventCount('event_count');

  const ChallengeRuleKind(this.wireName);
  final String wireName;
}

/// Declarative telemetry and data prerequisites required before offering a template.
@immutable
class ChallengeDataNeeds {
  const ChallengeDataNeeds({
    this.minLoggedDays = 0,
    this.minMicroCoverageRatio = 0.0,
    this.requiresScaleLogs = false,
    this.requiresWorkoutSchedule = false,
    this.requiresWorkoutLogs = false,
    this.minStepDays7d = 0,
    this.requiresTimestamps = false,
    this.requiresOilModifier = false,
    this.minWeekendOvershootPct,
    this.minDaysSinceWaistLog,
    this.minDaysSinceFullMeasurement,
    this.minProteinDeficitRatio,
    this.minLateNightSnackDays,
  });

  final int minLoggedDays;
  final double minMicroCoverageRatio;
  final bool requiresScaleLogs;
  final bool requiresWorkoutSchedule;
  final bool requiresWorkoutLogs;
  final int minStepDays7d;
  final bool requiresTimestamps;
  final bool requiresOilModifier;
  final double? minWeekendOvershootPct;
  final int? minDaysSinceWaistLog;
  final int? minDaysSinceFullMeasurement;
  final double? minProteinDeficitRatio;
  final int? minLateNightSnackDays;
}

/// Pure declarative specification for a weekly challenge template.
///
/// Adding a new template to the catalog requires adding a [ChallengeTemplateSpec]
/// entry only — zero engine code changes are required.
@immutable
class ChallengeTemplateSpec {
  const ChallengeTemplateSpec({
    required this.id,
    required this.family,
    required this.titleTemplate,
    required this.descriptionTemplate,
    required this.ruleKind,
    required this.metric,
    required this.signalGroup,
    this.wildcardSubtype,
    this.nutrientId,
    this.secondaryNutrientId,
    this.params = const {},
    this.dataNeeds = const ChallengeDataNeeds(),
    this.eligibleGoals = const {
      GoalType.fatLoss,
      GoalType.maintenance,
      GoalType.muscleGain,
    },
    this.eligibleDiets = allCanonicalDiets,
    this.isExtreme = false,
    this.week1Anchor = false,
    this.unit = 'days',
    required this.legacyChallengeType,
  });

  static const Set<String> allCanonicalDiets = {
    'vegan',
    'pure_veg',
    'eggetarian',
    'non_veg',
    'standard',
  };

  static const Set<String> b12FoodEligibleDiets = {
    'pure_veg',
    'eggetarian',
    'non_veg',
    'standard',
  };

  static const Set<String> fishEatingDiets = {
    'non_veg',
    'standard',
  };

  final String id;
  final ChallengeFamily family;
  final String titleTemplate;
  final String descriptionTemplate;
  final ChallengeRuleKind ruleKind;
  final String metric;
  final String signalGroup;
  final String? wildcardSubtype;
  final int? nutrientId;
  final int? secondaryNutrientId;
  final Map<String, Object?> params;
  final ChallengeDataNeeds dataNeeds;
  final Set<GoalType> eligibleGoals;
  final Set<String> eligibleDiets;
  final bool isExtreme;
  final bool week1Anchor;
  final String unit;
  final ChallengeType legacyChallengeType;

  /// Normalizes freeform/legacy diet strings into canonical catalog diet keys.
  static String normalizeDietType(String raw) {
    final lower = raw.trim().toLowerCase();
    switch (lower) {
      case 'vegan':
        return 'vegan';
      case 'pure_veg':
      case 'vegetarian':
      case 'veg':
        return 'pure_veg';
      case 'eggetarian':
      case 'ovo_vegetarian':
        return 'eggetarian';
      case 'non_veg':
      case 'non-veg':
      case 'omnivore':
        return 'non_veg';
      case 'standard':
      default:
        return 'standard';
    }
  }

  /// Whether this template is eligible for [goal] and [dietType].
  bool isEligibleFor(GoalType goal, String dietType) {
    final normalizedDiet = normalizeDietType(dietType);
    return eligibleGoals.contains(goal) &&
        eligibleDiets.contains(normalizedDiet);
  }
}
