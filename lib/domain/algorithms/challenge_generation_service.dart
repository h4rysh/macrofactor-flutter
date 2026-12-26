import 'dart:math' as math;

import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/challenge_history_analyzer.dart';
import 'package:sique/domain/algorithms/challenge_template_instantiator.dart';
import 'package:sique/domain/algorithms/whole_food_hint_service.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/common.dart';

export 'package:sique/domain/algorithms/whole_food_hint_service.dart'
    show WholeFoodHint;

/// Generates tailored behavioral, nutrient-gap, and wildcard challenges via a
/// declarative 57-template catalog and calibrated 6-step FNV-1a pipeline.
class ChallengeGenerationService {
  const ChallengeGenerationService._();

  /// Legacy lightweight habit generator (hydration permanently removed).
  static List<WeeklyChallengeModel> generateWeeklyChallenges({
    required MinedDeficitMetrics metrics,
    required DateTime weekStart,
    String userId = 'default_user',
    double? proteinTargetG,
  }) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    final now = DateTime.now();
    final candidates = <WeeklyChallengeModel>[];
    final targetP = (proteinTargetG ?? 150.0).round();

    if (metrics.proteinHitDays < 5) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_protein_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.proteinAnchor,
          title: 'Protein Anchor (${targetP}g/day)',
          description:
              'Hit your daily protein target of ${targetP}g on at least 5 days this week.',
          targetMetric: 'days_hit',
          targetValue: 5.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_protein_anchor',
          ruleKind: 'days_hit',
        ),
      );
    }

    if (metrics.avgFiberG < 22.0) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_fiber_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.fiberBuilder,
          title: 'Fiber & Satiety Builder',
          description:
              'Reach at least 25g of dietary fiber on 4 days this week.',
          targetMetric: 'fiber:25',
          targetValue: 4.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_fiber_staircase',
          ruleKind: 'days_hit',
        ),
      );
    }

    if (metrics.produceDays < 4) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_produce_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.produceBooster,
          title: 'Daily Produce Booster',
          description:
              'Eat 2+ servings of whole fruits or vegetables on 5 days this week.',
          targetMetric: 'days_hit',
          targetValue: 5.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_produce_booster',
          ruleKind: 'days_hit',
        ),
      );
    }

    if (metrics.weighInDays < 5) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_scale_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.scaleCadence,
          title: 'Morning Weigh-In Cadence',
          description:
              'Log 5 morning weigh-ins this week for clean expenditure estimation.',
          targetMetric: 'days_hit',
          targetValue: 5.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_weigh_in_cadence',
          ruleKind: 'event_count',
        ),
      );
    }

    if (!candidates.any((c) => c.type == ChallengeType.proteinAnchor) &&
        candidates.length < 2) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_protein_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.proteinAnchor,
          title: 'Protein Anchor (${targetP}g/day)',
          description: 'Hit your daily protein target on 6 days this week.',
          targetMetric: 'days_hit',
          targetValue: 6.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_protein_anchor',
          ruleKind: 'days_hit',
        ),
      );
    }
    if (!candidates.any((c) => c.type == ChallengeType.produceBooster) &&
        candidates.length < 2) {
      candidates.add(
        WeeklyChallengeModel(
          id: 'chk_${userId}_produce_${weekStart.millisecondsSinceEpoch}',
          userId: userId,
          type: ChallengeType.produceBooster,
          title: 'Produce Consistency',
          description: 'Log fruits or fresh vegetables on 6 days this week.',
          targetMetric: 'days_hit',
          targetValue: 6.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: now,
          templateId: 'hab_produce_booster',
          ruleKind: 'days_hit',
        ),
      );
    }

    return candidates.take(2).toList();
  }

  /// Generates a deterministic, calibrated `2+1` challenge deck using the
  /// 6-step declarative template pipeline:
  /// 1. Context & FNV-1a seed
  /// 2. Eligibility filter (goal, diet, retired, extreme flag, data needs, blacklists)
  /// 3. Instantiation with 65-80% calibration + staircase + whole-food prescription
  /// 4. Scoring (`severity`, `novelty`, `familiarity`, cooldown penalties)
  /// 5. Diversity selection (`2` gap fixes + `1` wildcard, never empty)
  /// 6. Render & freeze
  static List<WeeklyChallengeModel> generateAdaptiveChallengesV2({
    MinedDeficitMetricsV2? metrics,
    AllDataWeeklySnapshot? snapshot,
    CommonDatabase? db,
    required DateTime weekStart,
    String userId = 'default_user',
    double proteinTargetG = 150.0,
    double? dailyCalorieTargetKcal,
    GoalType? goalType,
    String? dietType,
    Set<String>? allergies,
    int plannedWorkoutDays = 3,
    bool? extremeWildcardsEnabled,
    Set<String>? retiredTemplateIds,
    Set<String>? excludedTemplateIds,
    List<WeeklyChallengeModel>? challengeHistory,
    List<ChallengeTemplateSpec>? catalog,
    int limit = 3,
  }) {
    final normalizedStart = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day,
    );
    final weekEnd = normalizedStart.add(const Duration(days: 7));
    final weekStartIso = ChallengeHistoryAnalyzer.fmtDate(normalizedStart);
    final now = normalizedStart;
    final activeCatalog = catalog ?? ChallengeCatalogDefinitions.all;
    final catalogById = {for (final s in activeCatalog) s.id: s};

    // Step 1: Build Context
    final effectiveUserId = snapshot?.userId ?? userId;
    final effectiveGoal = goalType ?? snapshot?.goalType ?? GoalType.fatLoss;
    final effectiveDiet = ChallengeTemplateSpec.normalizeDietType(
      dietType ?? snapshot?.dietType ?? 'standard',
    );
    final effectiveAllergies = (allergies ?? snapshot?.allergies ?? const {})
        .map((a) => a.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toSet();
    final safeProteinTarget = _resolveSafeProteinTarget(
      proteinTargetG: snapshot?.proteinTargetG ?? proteinTargetG,
    );
    final safeKcalTarget = WholeFoodHintService.resolveSafeKcalTarget(
      dailyCalorieTargetKcal ?? snapshot?.dailyAverageTargetKcal,
    );
    final effectiveExtremeEnabled =
        extremeWildcardsEnabled ??
        snapshot?.cooldowns.extremeWildcardsEnabled ??
        false;
    final effectiveRetired =
        retiredTemplateIds ??
        snapshot?.cooldowns.retiredChallengeTemplateIds ??
        const <String>{};
    final effectiveExcluded = excludedTemplateIds ?? const <String>{};
    final history =
        challengeHistory ??
        snapshot?.cooldowns.recentChallengeHistory28d ??
        const <WeeklyChallengeModel>[];

    final effectiveSnap =
        snapshot ??
        ChallengeHistoryAnalyzer.synthesizeSnapshotFromMetrics(
          userId: effectiveUserId,
          asOfDate: normalizedStart,
          goalType: effectiveGoal,
          dietType: effectiveDiet,
          allergies: effectiveAllergies,
          proteinTargetG: safeProteinTarget,
          calorieTargetKcal: safeKcalTarget,
          metrics: metrics,
          history: history,
          retiredTemplateIds: effectiveRetired,
          extremeWildcardsEnabled: effectiveExtremeEnabled,
        );

    final sortedAllergies = effectiveAllergies.toList()..sort();
    final seed = fnv1a32FromParts([
      effectiveUserId,
      weekStartIso,
      effectiveGoal.name,
      effectiveDiet,
      sortedAllergies.join(','),
    ]);

    final historyByTemplate = ChallengeHistoryAnalyzer.analyzeHistory(
      history,
      normalizedStart,
    );
    final recentWildcardSubtypes2w =
        ChallengeHistoryAnalyzer.recentWildcardSubtypesWithinWeeks(
          history,
          normalizedStart,
          2,
          catalogById: catalogById,
        );
    final recentNutrientIds3w =
        ChallengeHistoryAnalyzer.recentNutrientIdsWithinWeeks(
          history,
          normalizedStart,
          3,
          catalogById: catalogById,
        );
    final isFirstWeek =
        effectiveSnap.cooldowns.recentCheckIns.isEmpty &&
        history.isEmpty &&
        effectiveSnap.nutrition7d.loggedDays < 3;

    // Step 2, 3, & 4: Filter Eligible -> Instantiate -> Score
    final gapCandidates = <InstantiatedChallengeCandidate>[];
    final wildcardCandidates = <InstantiatedChallengeCandidate>[];

    for (final spec in activeCatalog) {
      if (!ChallengeTemplateInstantiator.passesEligibility(
        spec: spec,
        goalType: effectiveGoal,
        dietType: effectiveDiet,
        extremeWildcardsEnabled: effectiveExtremeEnabled,
        retiredTemplateIds: effectiveRetired,
        excludedTemplateIds: effectiveExcluded,
        historyStats: historyByTemplate[spec.id],
        snapshot: effectiveSnap,
        plannedWorkoutDays: plannedWorkoutDays,
        safeProteinTarget: safeProteinTarget,
      )) {
        continue;
      }

      final instantiated = ChallengeTemplateInstantiator.instantiateAndScore(
        spec: spec,
        snapshot: effectiveSnap,
        db: db,
        userId: effectiveUserId,
        dietType: effectiveDiet,
        allergies: effectiveAllergies,
        safeProteinTarget: safeProteinTarget,
        safeKcalTarget: safeKcalTarget,
        plannedWorkoutDays: plannedWorkoutDays,
        weekStart: normalizedStart,
        weekEnd: weekEnd,
        weekStartIso: weekStartIso,
        createdAt: now,
        seed: seed,
        stats: historyByTemplate[spec.id],
        recentNutrientIds3w: recentNutrientIds3w,
        isFirstWeek: isFirstWeek,
      );

      if (instantiated == null) continue;

      if (spec.family == ChallengeFamily.wildcard) {
        wildcardCandidates.add(instantiated);
      } else {
        gapCandidates.add(instantiated);
      }
    }

    // Step 5: Diversity 2+1 Selection
    gapCandidates.sort((a, b) => b.score.compareTo(a.score));
    wildcardCandidates.sort((a, b) => b.score.compareTo(a.score));

    final selectedGaps = _selectGapChallenges(
      candidates: gapCandidates,
      historyByTemplate: historyByTemplate,
      maxCount: limit < 2 ? limit : 2,
    );

    final selectedWildcard = limit >= 3 || selectedGaps.length < limit
        ? _selectWildcardChallenge(
            candidates: wildcardCandidates,
            historyByTemplate: historyByTemplate,
            recentWildcardSubtypes2w: recentWildcardSubtypes2w,
            seed: seed,
          )
        : null;

    final deck = <WeeklyChallengeModel>[
      ...selectedGaps,
      if (selectedWildcard != null) selectedWildcard,
    ];

    // Safety net: ensure deck is never empty even under extreme exclusion lists
    if (deck.length < math.min(3, limit)) {
      final usedIds = deck.map((c) => c.templateId).whereType<String>().toSet();
      for (final c in gapCandidates) {
        if (deck.where((d) => !d.isWildcard).length >= 2) break;
        if (!usedIds.contains(c.spec.id)) {
          deck.add(c.challenge);
          usedIds.add(c.spec.id);
        }
      }
    }

    return deck.take(limit).toList(growable: false);
  }

  /// Queries [db] for up to 3 diet- and allergen-safe single-ingredient
  /// whole-food hints from distinct food classes/subgroups for [nutrientId].
  static List<WholeFoodHint> findWholeFoodHintsForNutrient({
    required CommonDatabase db,
    required int nutrientId,
    int? secondaryNutrientId,
    required String dietType,
    required Set<String> userAllergies,
    required double dailyCalorieTargetKcal,
    required double gapAmount,
    required double targetRda,
    Set<int> recent30dFoodIds = const {},
    int seed = 0,
  }) => WholeFoodHintService.findWholeFoodHintsForNutrient(
    db: db,
    nutrientId: nutrientId,
    secondaryNutrientId: secondaryNutrientId,
    dietType: dietType,
    userAllergies: userAllergies,
    dailyCalorieTargetKcal: dailyCalorieTargetKcal,
    gapAmount: gapAmount,
    targetRda: targetRda,
    recent30dFoodIds: recent30dFoodIds,
    seed: seed,
  );

  /// Queries [db] for up to 3 diet- and allergen-safe single-ingredient
  /// protein whole-food hints for protein shortfall challenges.
  static List<WholeFoodHint> findWholeFoodHintsForProtein({
    required CommonDatabase db,
    required String dietType,
    required Set<String> userAllergies,
    required double dailyCalorieTargetKcal,
    required double proteinGapG,
    Set<int> recent30dFoodIds = const {},
    int seed = 0,
  }) => WholeFoodHintService.findWholeFoodHintsForProtein(
    db: db,
    dietType: dietType,
    userAllergies: userAllergies,
    dailyCalorieTargetKcal: dailyCalorieTargetKcal,
    proteinGapG: proteinGapG,
    recent30dFoodIds: recent30dFoodIds,
    seed: seed,
  );

  /// Queries local SQLite foods to suggest up to 3 diet- and allergen-safe
  /// actionable foods for [challenge].
  static List<({String name, String badge})> suggestFixingFoods(
    AppDatabase db,
    WeeklyChallengeModel challenge, {
    String? dietType,
    Set<String>? userAllergies,
    double? dailyCalorieTargetKcal,
  }) => WholeFoodHintService.suggestFixingFoods(
    db,
    challenge,
    dietType: dietType,
    userAllergies: userAllergies,
    dailyCalorieTargetKcal: dailyCalorieTargetKcal,
  );

  static double _resolveSafeProteinTarget({required double proteinTargetG}) {
    if (!proteinTargetG.isFinite || proteinTargetG <= 0) return 150.0;
    return proteinTargetG.clamp(50.0, 350.0);
  }

  static List<WeeklyChallengeModel> _selectGapChallenges({
    required List<InstantiatedChallengeCandidate> candidates,
    required Map<String, HistoryTemplateStats> historyByTemplate,
    required int maxCount,
  }) {
    if (maxCount <= 0 || candidates.isEmpty) return const [];

    final selected = <InstantiatedChallengeCandidate>[];
    final usedSignalGroups = <String>{};
    var nutrientGapCount = 0;

    bool canPick(
      InstantiatedChallengeCandidate c, {
      required bool enforceCooldown2w,
      required bool enforceShare25,
      required bool enforceNutrientCap,
    }) {
      if (usedSignalGroups.contains(c.spec.signalGroup)) return false;

      if (enforceNutrientCap &&
          c.spec.family == ChallengeFamily.nutrientGap &&
          nutrientGapCount >= 1) {
        final prevGap = selected.firstWhere(
          (s) => s.spec.family == ChallengeFamily.nutrientGap,
        );
        if (prevGap.severity <= 0.40 || c.severity <= 0.40) {
          return false;
        }
      }

      final stats = historyByTemplate[c.spec.id];
      if (enforceCooldown2w &&
          stats != null &&
          (stats.weeksAgoLastSeen ?? 99) < 2 &&
          !stats.lastFailed) {
        return false;
      }
      if (enforceShare25 &&
          stats != null &&
          (stats.appearanceShare > 0.25 || stats.prospectiveShare > 0.25)) {
        return false;
      }
      return true;
    }

    void runPass({
      required bool enforceCooldown2w,
      required bool enforceShare25,
      required bool enforceNutrientCap,
    }) {
      for (final c in candidates) {
        if (selected.length >= maxCount) break;
        if (selected.any((s) => s.spec.id == c.spec.id)) continue;
        if (canPick(
          c,
          enforceCooldown2w: enforceCooldown2w,
          enforceShare25: enforceShare25,
          enforceNutrientCap: enforceNutrientCap,
        )) {
          selected.add(c);
          usedSignalGroups.add(c.spec.signalGroup);
          if (c.spec.family == ChallengeFamily.nutrientGap) {
            nutrientGapCount++;
          }
        }
      }
    }

    // Strict pass first, then progressively relax only if needed to avoid empty slots
    runPass(
      enforceCooldown2w: true,
      enforceShare25: true,
      enforceNutrientCap: true,
    );
    if (selected.length < maxCount) {
      runPass(
        enforceCooldown2w: true,
        enforceShare25: false,
        enforceNutrientCap: true,
      );
    }
    if (selected.length < maxCount) {
      runPass(
        enforceCooldown2w: false,
        enforceShare25: false,
        enforceNutrientCap: true,
      );
    }
    if (selected.length < maxCount) {
      runPass(
        enforceCooldown2w: false,
        enforceShare25: false,
        enforceNutrientCap: false,
      );
    }

    return selected.map((e) => e.challenge).toList(growable: false);
  }

  static WeeklyChallengeModel? _selectWildcardChallenge({
    required List<InstantiatedChallengeCandidate> candidates,
    required Map<String, HistoryTemplateStats> historyByTemplate,
    required Set<String> recentWildcardSubtypes2w,
    required int seed,
  }) {
    if (candidates.isEmpty) return null;

    List<InstantiatedChallengeCandidate> filterPool({
      required bool enforceSubtypeCooldown,
      required bool enforceTemplateCooldown,
      required bool enforceShare25,
    }) {
      return candidates.where((c) {
        if (enforceSubtypeCooldown &&
            c.spec.wildcardSubtype != null &&
            recentWildcardSubtypes2w.contains(c.spec.wildcardSubtype)) {
          return false;
        }
        final stats = historyByTemplate[c.spec.id];
        if (enforceTemplateCooldown &&
            stats != null &&
            (stats.weeksAgoLastSeen ?? 99) < 2 &&
            !stats.lastFailed) {
          return false;
        }
        if (enforceShare25 &&
            stats != null &&
            (stats.appearanceShare > 0.25 || stats.prospectiveShare > 0.25)) {
          return false;
        }
        return true;
      }).toList();
    }

    var pool = filterPool(
      enforceSubtypeCooldown: true,
      enforceTemplateCooldown: true,
      enforceShare25: true,
    );
    if (pool.isEmpty) {
      pool = filterPool(
        enforceSubtypeCooldown: true,
        enforceTemplateCooldown: true,
        enforceShare25: false,
      );
    }
    if (pool.isEmpty) {
      pool = filterPool(
        enforceSubtypeCooldown: true,
        enforceTemplateCooldown: false,
        enforceShare25: false,
      );
    }
    if (pool.isEmpty) {
      pool = candidates;
    }

    final topScore = pool.first.score;
    final topBand = pool.where((c) => c.score >= topScore - 15.0).toList();
    final idx = seed.abs() % topBand.length;
    return topBand[idx].challenge;
  }
}
