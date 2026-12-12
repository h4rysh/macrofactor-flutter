import 'package:clock/clock.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/coaching_data_aggregator.dart';
import 'package:sique/data/local/coaching_snapshot_builders.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/algorithms/challenge_history_analyzer.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Pure helper orchestrating V2 deck generation and slot-preserving replacement
/// (`Swap` / `"Not for me"`) against [AppDatabase].
class ChallengeSlotReplacer {
  const ChallengeSlotReplacer._();

  static bool hasFoodsTable(AppDatabase db) {
    final res = db.rawDb.select(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
    );
    return res.isNotEmpty;
  }

  static Set<String> loadRetiredTemplateIds(AppDatabase db, String uid) {
    final raw = db.settingsDao.getSetting(
      'retired_challenge_templates',
      '',
      userId: uid,
    );
    return CoachingSnapshotBuilders.buildCoachingCooldowns(
      end: clock.now(),
      profile: null,
      activeProgram: null,
      allCheckInsUpToEnd: const [],
      activeChallenges: const [],
      recentHistory28d: const [],
      goalStartSetting: null,
      lastDietBreakSetting: null,
      lastRefeedSetting: null,
      retiredTemplatesRaw: raw,
      extremeWildcardsEnabled: true,
    ).retiredChallengeTemplateIds;
  }

  static List<WeeklyChallengeModel> generateDeckForWindow(
    AppDatabase db, {
    required UserProfile profile,
    required DateTime now,
    required DateTime weekStart,
  }) {
    final uid = db.currentUserId;
    final program = db.getCoachingProgram(userId: uid);
    final pTarget = (profile.programMode == ProgramMode.manual &&
            profile.customProteinGrams != null)
        ? profile.customProteinGrams!
        : profile.proteinPreference.gramsPerKg * profile.currentWeightKg;
    final mined = db.challengesDao.mineDeficitMetricsV2(
      proteinTargetG: pTarget,
      weightKg: profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0,
      isFemale: !profile.isMale,
      referenceDate: now,
    );
    final hasFoods = hasFoodsTable(db);
    final snapshot = hasFoods
        ? CoachingDataAggregator(db).aggregate(userId: uid, asOfDate: now)
        : null;
    final retired = loadRetiredTemplateIds(db, uid);
    final extremeEnabled = db.settingsDao
            .getSetting(
              'challenges_extreme_wildcards_enabled',
              'true',
              userId: uid,
            )
            .toLowerCase() !=
        'false';

    var newChallenges = ChallengeGenerationService.generateAdaptiveChallengesV2(
      metrics: mined,
      snapshot: snapshot,
      db: hasFoods ? db.rawDb : null,
      weekStart: weekStart,
      userId: uid,
      proteinTargetG: pTarget,
      dailyCalorieTargetKcal:
          program?.dailyAverageCalories ?? profile.customCalories,
      goalType: profile.goalType,
      dietType: profile.dietType,
      allergies: profile.allergies,
      plannedWorkoutDays: program?.workoutDays.length ?? 3,
      extremeWildcardsEnabled: extremeEnabled,
      retiredTemplateIds: retired,
      limit: 3,
    );
    if (newChallenges.isEmpty) {
      newChallenges = ChallengeGenerationService.generateWeeklyChallenges(
        metrics: mined,
        weekStart: weekStart,
        userId: uid,
        proteinTargetG: pTarget,
      );
    }
    return newChallenges;
  }

  static List<WeeklyChallengeModel> replaceSlot(
    AppDatabase db, {
    required List<WeeklyChallengeModel> currentList,
    required WeeklyChallengeModel target,
    required UserProfile profile,
    required DateTime now,
  }) {
    final uid = db.currentUserId;
    final program = db.getCoachingProgram(userId: uid);
    final pTarget = (profile.programMode == ProgramMode.manual &&
            profile.customProteinGrams != null)
        ? profile.customProteinGrams!
        : profile.proteinPreference.gramsPerKg * profile.currentWeightKg;

    db.challengesDao.updateChallengeStatus(
      target.id,
      ChallengeStatus.dismissed,
      userId: uid,
    );

    final weekStart = target.weekStartDate;
    final weekStartIso = ChallengeHistoryAnalyzer.fmtDate(weekStart);
    final otherActiveTemplateIds = currentList
        .where((c) => c.id != target.id)
        .map((c) => c.templateId)
        .whereType<String>()
        .toSet();
    final sameWeekDismissedIds = _loadSameWeekDismissedTemplateIds(
      db,
      uid: uid,
      weekStartIso: weekStartIso,
    );
    final retired = loadRetiredTemplateIds(db, uid);
    final extremeEnabled = db.settingsDao
            .getSetting(
              'challenges_extreme_wildcards_enabled',
              'true',
              userId: uid,
            )
            .toLowerCase() !=
        'false';
    final hasFoods = hasFoodsTable(db);
    final snapshot = hasFoods
        ? CoachingDataAggregator(db).aggregate(userId: uid, asOfDate: now)
        : null;
    final mined = db.challengesDao.mineDeficitMetricsV2(
      proteinTargetG: pTarget,
      weightKg: profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0,
      isFemale: !profile.isMale,
      referenceDate: now,
    );

    final slotCatalog = ChallengeCatalogDefinitions.all
        .where(
            (s) => (s.family == ChallengeFamily.wildcard) == target.isWildcard)
        .toList(growable: false);

    WeeklyChallengeModel? pickCandidate({
      required Set<String> excludedTemplateIds,
      required bool forceMinLoggedFallback,
    }) {
      final effectiveMetrics = forceMinLoggedFallback
          ? MinedDeficitMetricsV2(
              totalLoggedDays:
                  mined.totalLoggedDays < 1 ? 1 : mined.totalLoggedDays,
              proteinHitDays: mined.proteinHitDays,
              avgFiberG: mined.avgFiberG,
              produceDays: mined.produceDays,
              weighInDays: mined.weighInDays,
              avgHydrationMl: mined.avgHydrationMl,
              avgDailyProteinG: mined.avgDailyProteinG,
              workoutDays: mined.workoutDays,
              extendedFastCount: mined.extendedFastCount,
              lateNightSnackDays: mined.lateNightSnackDays,
              daysSinceLastMeasurement: mined.daysSinceLastMeasurement,
              adaptiveWaterTargetMl: mined.adaptiveWaterTargetMl,
              worstNutrientId: mined.worstNutrientId,
              worstNutrientName: mined.worstNutrientName,
              worstNutrientUnit: mined.worstNutrientUnit,
              worstNutrientRda: mined.worstNutrientRda,
              worstNutrientDailyAvg: mined.worstNutrientDailyAvg,
              worstNutrientDeficitRatio: mined.worstNutrientDeficitRatio,
            )
          : mined;

      final candidates =
          ChallengeGenerationService.generateAdaptiveChallengesV2(
        metrics: effectiveMetrics,
        snapshot: forceMinLoggedFallback ? null : snapshot,
        db: hasFoods ? db.rawDb : null,
        weekStart: weekStart,
        userId: uid,
        proteinTargetG: pTarget,
        dailyCalorieTargetKcal:
            program?.dailyAverageCalories ?? profile.customCalories,
        goalType: profile.goalType,
        dietType: profile.dietType,
        allergies: profile.allergies,
        plannedWorkoutDays: program?.workoutDays.length ?? 3,
        extremeWildcardsEnabled: extremeEnabled,
        retiredTemplateIds: retired,
        excludedTemplateIds: excludedTemplateIds,
        catalog: slotCatalog,
        limit: 3,
      );
      return candidates
          .where((c) =>
              c.isWildcard == target.isWildcard &&
              c.id != target.id &&
              !otherActiveTemplateIds.contains(c.templateId))
          .firstOrNull;
    }

    var replacement = pickCandidate(
      excludedTemplateIds: {
        ...otherActiveTemplateIds,
        ...sameWeekDismissedIds,
        if (target.templateId != null) target.templateId!,
      },
      forceMinLoggedFallback: false,
    );
    replacement ??= pickCandidate(
      excludedTemplateIds: {
        ...otherActiveTemplateIds,
        if (target.templateId != null) target.templateId!,
      },
      forceMinLoggedFallback: false,
    );
    replacement ??= pickCandidate(
      excludedTemplateIds: {
        ...otherActiveTemplateIds,
        if (target.templateId != null) target.templateId!,
      },
      forceMinLoggedFallback: true,
    );

    final nextList = <WeeklyChallengeModel>[];
    var inserted = false;
    WeeklyChallengeModel? persistedReplacement;
    if (replacement != null) {
      final uniqueId = _ensureUniqueChallengeId(db, uid, replacement.id, now);
      persistedReplacement = replacement.copyWith(
        id: uniqueId,
        weekStartDate: target.weekStartDate,
        weekEndDate: target.weekEndDate,
        createdAt: now,
      );
      db.challengesDao.upsertChallenge(persistedReplacement, userId: uid);
    }

    for (final c in currentList) {
      if (c.id == target.id) {
        if (persistedReplacement != null) {
          nextList.add(persistedReplacement);
          inserted = true;
        }
      } else {
        nextList.add(c);
      }
    }
    if (!inserted && persistedReplacement != null) {
      nextList.add(persistedReplacement);
    }
    return nextList;
  }

  static Set<String> _loadSameWeekDismissedTemplateIds(
    AppDatabase db, {
    required String uid,
    required String weekStartIso,
  }) {
    final stmt = db.rawDb.prepare('''
      SELECT template_id FROM weekly_challenges
      WHERE user_id = ? AND status = 'dismissed' AND week_start_date = ?
        AND template_id IS NOT NULL;
    ''');
    try {
      return stmt
          .select([uid, weekStartIso])
          .map((r) => r['template_id'] as String?)
          .whereType<String>()
          .toSet();
    } finally {
      stmt.dispose();
    }
  }

  static String _ensureUniqueChallengeId(
    AppDatabase db,
    String uid,
    String candidateId,
    DateTime now,
  ) {
    final exists = db.rawDb.select(
      'SELECT 1 FROM weekly_challenges WHERE id = ? AND user_id = ? LIMIT 1;',
      [candidateId, uid],
    ).isNotEmpty;
    if (!exists) return candidateId;
    final suffix = fnv1a32FromParts([candidateId, now.toIso8601String()]);
    return '${candidateId}_$suffix';
  }
}
