import 'dart:developer' as developer;

import 'package:intl/intl.dart';
import 'package:sique/data/local/dao/challenge_nutrient_evaluator.dart';
import 'package:sique/data/local/dao/challenge_rule_evaluator.dart';
import 'package:sique/data/local/dao/deficit_mining_v2.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/common.dart';

export 'package:sique/data/local/dao/deficit_mining_v2.dart'
    show MinedDeficitMetricsV2;

/// Metrics mined from local SQLite logs to identify habit vulnerabilities.
class MinedDeficitMetrics {
  const MinedDeficitMetrics({
    required this.totalLoggedDays,
    required this.proteinHitDays,
    required this.avgFiberG,
    required this.produceDays,
    required this.weighInDays,
    required this.avgHydrationMl,
  });

  final int totalLoggedDays;
  final int proteinHitDays;
  final double avgFiberG;
  final int produceDays;
  final int weighInDays;
  final int avgHydrationMl;
}

/// Data Access Object managing weekly behavioral habit challenges and deficit mining.
class ChallengesDao {
  static String _formatLocalDate(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    return DateFormat('yyyy-MM-dd').format(local);
  }

  ChallengesDao(
    this._db, {
    this.userId = 'default_user',
    String Function()? userIdProvider,
  }) : _userIdProvider = userIdProvider;

  final CommonDatabase _db;
  String userId;
  String Function()? _userIdProvider;

  set userIdProvider(String Function()? provider) => _userIdProvider = provider;

  /// Active tenant user id for multi-tenant data scoping.
  String get effectiveUserId =>
      _userIdProvider != null ? _userIdProvider!() : userId;

  /// Saves or updates a weekly challenge record.
  void upsertChallenge(WeeklyChallengeModel challenge, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      INSERT INTO weekly_challenges (
        id, user_id, type, title, description, target_metric, target_value,
        current_value, unit, status, week_start_date, week_end_date,
        completed_at, created_at, template_id, rule_kind, rule_payload,
        hint_food_ids, is_wildcard
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title = excluded.title,
        description = excluded.description,
        target_metric = excluded.target_metric,
        target_value = excluded.target_value,
        current_value = excluded.current_value,
        unit = excluded.unit,
        status = excluded.status,
        week_start_date = excluded.week_start_date,
        week_end_date = excluded.week_end_date,
        completed_at = excluded.completed_at,
        template_id = excluded.template_id,
        rule_kind = excluded.rule_kind,
        rule_payload = excluded.rule_payload,
        hint_food_ids = excluded.hint_food_ids,
        is_wildcard = excluded.is_wildcard
      WHERE weekly_challenges.user_id = excluded.user_id;
    ''');

    try {
      stmt.execute([
        challenge.id,
        uid,
        challenge.type.name,
        challenge.title,
        challenge.description,
        challenge.targetMetric,
        challenge.targetValue,
        challenge.currentValue,
        challenge.unit,
        challenge.status.name,
        _formatLocalDate(challenge.weekStartDate),
        _formatLocalDate(challenge.weekEndDate),
        challenge.completedAt?.toIso8601String(),
        challenge.createdAt.toIso8601String(),
        challenge.templateId,
        challenge.ruleKind ?? 'habit',
        challenge.rulePayload,
        WeeklyChallengeModel.serializeHintFoodIdsForDb(challenge.hintFoodIds),
        challenge.isWildcard ? 1 : 0,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Archives currently active challenges for [userId] and inserts/activates [nextChallenges].
  void replaceActiveChallenges(
    List<WeeklyChallengeModel> nextChallenges, {
    DateTime? archivedAt,
    String? userId,
    bool manageTransaction = true,
  }) {
    final uid = userId ?? effectiveUserId;
    final archiveTime = archivedAt ?? DateTime.now();
    if (manageTransaction) {
      _db.execute('BEGIN TRANSACTION;');
    }
    try {
      final currentActive = getActiveChallenges(userId: uid);
      final nextIds = nextChallenges.map((c) => c.id).toSet();
      for (final ch in currentActive) {
        if (nextIds.contains(ch.id)) continue;
        final archivedStatus =
            ch.isFulfilled ? ChallengeStatus.completed : ChallengeStatus.failed;
        updateChallengeStatus(
          ch.id,
          archivedStatus,
          completedAt: ch.isFulfilled ? (ch.completedAt ?? archiveTime) : null,
          userId: uid,
        );
      }
      for (final ch in nextChallenges) {
        upsertChallenge(
          ch.copyWith(
            userId: uid,
            status: ChallengeStatus.active,
            clearCompletedAt: true,
          ),
          userId: uid,
        );
      }
      if (manageTransaction) {
        _db.execute('COMMIT;');
      }
    } catch (_) {
      if (manageTransaction) {
        try {
          _db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in ChallengesDao transaction',
            name: 'ChallengesDao',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
      }
      rethrow;
    }
  }

  /// Restores [previousChallenges] for [userId] while discarding active,
  /// [discardChallengeIds], and any mid-week swap/retirement replacement rows
  /// created during the reverted check-in week cleanly.
  void restoreChallengesSnapshot(
    List<WeeklyChallengeModel> previousChallenges, {
    Iterable<String> discardChallengeIds = const [],
    DateTime? discardCreatedAtOrAfter,
    String? userId,
    bool manageTransaction = true,
  }) {
    final uid = userId ?? effectiveUserId;
    final previousIds = previousChallenges.map((c) => c.id).toSet();
    final currentActiveIds = getActiveChallenges(userId: uid).map((c) => c.id);
    final discardSet = discardChallengeIds.toSet();
    final idsToDiscard = <String>{
      ...currentActiveIds,
      ...discardSet,
    };

    var cutoffIso = discardCreatedAtOrAfter?.toIso8601String();
    if (cutoffIso == null && discardSet.isNotEmpty) {
      final placeholders = List.filled(discardSet.length, '?').join(',');
      final minStmt = _db.prepare('''
        SELECT MIN(created_at) AS min_ca
        FROM weekly_challenges
        WHERE user_id = ? AND id IN ($placeholders);
      ''');
      try {
        final rows = minStmt.select([uid, ...discardSet]);
        if (rows.isNotEmpty) {
          cutoffIso = rows.first['min_ca'] as String?;
        }
      } finally {
        minStmt.dispose();
      }
    }
    if (cutoffIso != null) {
      final extraStmt = _db.prepare('''
        SELECT id FROM weekly_challenges
        WHERE user_id = ? AND created_at >= ?;
      ''');
      try {
        for (final r in extraStmt.select([uid, cutoffIso])) {
          final id = r['id'] as String?;
          if (id != null && id.isNotEmpty) {
            idsToDiscard.add(id);
          }
        }
      } finally {
        extraStmt.dispose();
      }
    }
    idsToDiscard.removeAll(previousIds);

    if (manageTransaction) {
      _db.execute('BEGIN TRANSACTION;');
    }
    try {
      if (idsToDiscard.isNotEmpty) {
        final delProgressStmt = _db.prepare('''
          DELETE FROM challenge_daily_progress
          WHERE challenge_id = ?
            AND EXISTS (
              SELECT 1 FROM weekly_challenges wc
              WHERE wc.id = challenge_daily_progress.challenge_id
                AND wc.user_id = ?
            );
        ''');
        final delChallengeStmt = _db.prepare(
          'DELETE FROM weekly_challenges WHERE id = ? AND user_id = ?;',
        );
        try {
          for (final id in idsToDiscard) {
            delProgressStmt.execute([id, uid]);
            delChallengeStmt.execute([id, uid]);
          }
        } finally {
          delProgressStmt.dispose();
          delChallengeStmt.dispose();
        }
      }

      for (final ch in previousChallenges) {
        upsertChallenge(ch.copyWith(userId: uid), userId: uid);
      }

      if (manageTransaction) {
        _db.execute('COMMIT;');
      }
    } catch (_) {
      if (manageTransaction) {
        try {
          _db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in ChallengesDao transaction',
            name: 'ChallengesDao',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
      }
      rethrow;
    }
  }

  /// Retrieves all currently active challenges for the tenant.
  List<WeeklyChallengeModel> getActiveChallenges({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      "SELECT * FROM weekly_challenges WHERE user_id = ? AND status = 'active' ORDER BY created_at DESC;",
    );

    try {
      final rows = stmt.select([uid]);
      return rows.map(WeeklyChallengeModel.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves past completed or dismissed challenges.
  List<WeeklyChallengeModel> getChallengeHistory({
    int? limit = 20,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final sql = limit != null
        ? "SELECT * FROM weekly_challenges WHERE user_id = ? AND status != 'active' ORDER BY created_at DESC LIMIT ?;"
        : "SELECT * FROM weekly_challenges WHERE user_id = ? AND status != 'active' ORDER BY created_at DESC;";
    final stmt = _db.prepare(sql);

    try {
      final rows =
          limit != null ? stmt.select([uid, limit]) : stmt.select([uid]);
      return rows.map(WeeklyChallengeModel.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Returns the exact count of completed challenges for [userId].
  int countCompletedChallenges({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      "SELECT COUNT(*) AS cnt FROM weekly_challenges WHERE user_id = ? AND status = 'completed';",
    );
    try {
      final rows = stmt.select([uid]);
      if (rows.isEmpty) return 0;
      return (rows.first['cnt'] as int?) ?? 0;
    } finally {
      stmt.dispose();
    }
  }

  /// Updates progress and status for an existing challenge.
  void updateChallengeProgress(
    String challengeId,
    double currentValue, {
    ChallengeStatus? status,
    DateTime? completedAt,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      UPDATE weekly_challenges
      SET current_value = ?,
          status = COALESCE(?, status),
          completed_at = CASE
            WHEN ? = 'completed' THEN COALESCE(?, completed_at)
            WHEN ? IS NOT NULL THEN NULL
            ELSE completed_at
          END
      WHERE id = ? AND user_id = ?;
    ''');

    try {
      stmt.execute([
        currentValue,
        status?.name,
        status?.name,
        completedAt?.toIso8601String(),
        status?.name,
        challengeId,
        uid,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Updates only the status and completion time of a challenge.
  void updateChallengeStatus(
    String challengeId,
    ChallengeStatus status, {
    DateTime? completedAt,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      UPDATE weekly_challenges
      SET status = ?,
          completed_at = CASE
            WHEN ? = 'completed' THEN COALESCE(?, completed_at)
            ELSE NULL
          END
      WHERE id = ? AND user_id = ?;
    ''');

    try {
      stmt.execute([
        status.name,
        status.name,
        completedAt?.toIso8601String(),
        challengeId,
        uid,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Records daily progress entry for a challenge.
  void recordDailyProgress(
    String challengeId,
    String dateStr,
    double achievedValue,
    bool isHit, {
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final id = '${challengeId}_$dateStr';
    final stmt = _db.prepare('''
      INSERT INTO challenge_daily_progress (id, challenge_id, date, achieved_value, is_target_hit)
      SELECT ?, ?, ?, ?, ?
      WHERE EXISTS (
        SELECT 1 FROM weekly_challenges wc
        WHERE wc.id = ? AND wc.user_id = ?
      )
      ON CONFLICT(challenge_id, date) DO UPDATE SET
        achieved_value = excluded.achieved_value,
        is_target_hit = excluded.is_target_hit;
    ''');

    try {
      stmt.execute([
        id,
        challengeId,
        dateStr,
        achievedValue,
        isHit ? 1 : 0,
        challengeId,
        uid,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Evaluates all currently active challenges for [userId] against SQLite logs
  /// and returns the updated active list.
  List<WeeklyChallengeModel> evaluateActiveChallenges({
    required double proteinTargetG,
    double? dailyCalorieTargetKcal,
    Set<int>? scheduledWorkoutWeekdays,
    DateTime? referenceDate,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final active = getActiveChallenges(userId: uid);
    if (active.isEmpty) return const [];

    final updated = <WeeklyChallengeModel>[];
    for (final ch in active) {
      final res = syncChallengeWithLogsDetailed(
        ch,
        proteinTargetG: proteinTargetG,
        dailyCalorieTargetKcal: dailyCalorieTargetKcal,
        scheduledWorkoutWeekdays: scheduledWorkoutWeekdays,
        referenceDate: referenceDate,
        userId: uid,
      );
      final isDone = res.syncedValue >= ch.targetValue;
      final nextStatus = isDone
          ? ChallengeStatus.completed
          : (ch.status == ChallengeStatus.completed
              ? ChallengeStatus.active
              : ch.status);
      updated.add(
        ch.copyWith(
          currentValue: res.syncedValue,
          status: nextStatus,
          completedAt: isDone
              ? (ch.completedAt ?? referenceDate ?? DateTime.now())
              : null,
          clearCompletedAt: !isDone,
        ),
      );
    }
    return updated;
  }

  /// Automatically evaluates [challenge] against actual SQLite logs within
  /// `[weekStartDate, weekEndDate]` and updates `challenge_daily_progress`,
  /// `weekly_challenges`, and `day_completions` (for qualifying wildcards).
  /// Returns the synced hit/aggregate value.
  double syncChallengeWithLogs(
    WeeklyChallengeModel challenge, {
    required double proteinTargetG,
    double? dailyCalorieTargetKcal,
    Set<int>? scheduledWorkoutWeekdays,
    DateTime? referenceDate,
    String? userId,
    bool manageTransaction = true,
  }) {
    return syncChallengeWithLogsDetailed(
      challenge,
      proteinTargetG: proteinTargetG,
      dailyCalorieTargetKcal: dailyCalorieTargetKcal,
      scheduledWorkoutWeekdays: scheduledWorkoutWeekdays,
      referenceDate: referenceDate,
      userId: userId,
      manageTransaction: manageTransaction,
    ).syncedValue;
  }

  /// Evaluates [challenge] and returns both the synced value and whether any
  /// `day_completions` row was written (e.g. `800 kcal Spike Day`).
  ({double syncedValue, bool dayCompletionsUpdated})
      syncChallengeWithLogsDetailed(
    WeeklyChallengeModel challenge, {
    required double proteinTargetG,
    double? dailyCalorieTargetKcal,
    Set<int>? scheduledWorkoutWeekdays,
    DateTime? referenceDate,
    String? userId,
    bool manageTransaction = true,
  }) {
    final uid = userId ?? effectiveUserId;
    final startStr = _formatLocalDate(challenge.weekStartDate);
    final endStr = _formatLocalDate(challenge.weekEndDate);

    final eval = ChallengeRuleEvaluator.evaluate(
      _db,
      challenge,
      userId: uid,
      startStr: startStr,
      endStr: endStr,
      proteinTargetG: proteinTargetG,
      dailyCalorieTargetKcal: dailyCalorieTargetKcal,
      scheduledWorkoutWeekdays: scheduledWorkoutWeekdays,
      referenceDate: referenceDate,
    );

    if (!eval.updateDailyProgress) {
      final isDone = eval.currentValue >= challenge.targetValue;
      final nextStatus = isDone
          ? ChallengeStatus.completed
          : (challenge.status == ChallengeStatus.completed
              ? ChallengeStatus.active
              : challenge.status);
      final preservedCompletedAt = isDone
          ? (challenge.completedAt ?? referenceDate ?? DateTime.now())
          : null;
      if ((eval.currentValue - challenge.currentValue).abs() > 0.1 ||
          nextStatus != challenge.status) {
        updateChallengeProgress(
          challenge.id,
          eval.currentValue,
          status: nextStatus,
          completedAt: preservedCompletedAt,
          userId: uid,
        );
      }
      return (syncedValue: eval.currentValue, dayCompletionsUpdated: false);
    }

    var dayCompletionsUpdated = false;
    if (manageTransaction) {
      _db.execute('BEGIN TRANSACTION;');
    }
    try {
      // Reconcile daily progress within the challenge window so undone/deleted logs revert cleanly.
      final resetStmt = _db.prepare('''
        UPDATE challenge_daily_progress
        SET is_target_hit = 0
        WHERE challenge_id = ? AND date >= ? AND date <= ?
          AND EXISTS (
            SELECT 1 FROM weekly_challenges wc
            WHERE wc.id = challenge_daily_progress.challenge_id AND wc.user_id = ?
          );
      ''');
      try {
        resetStmt.execute([challenge.id, startStr, endStr, uid]);
      } finally {
        resetStmt.dispose();
      }

      for (final (dateStr, val) in eval.hitDates) {
        recordDailyProgress(challenge.id, dateStr, val, true, userId: uid);
      }

      if (eval.autoCompleteDates.isNotEmpty) {
        dayCompletionsUpdated = ChallengeNutrientEvaluator.markDayCompletions(
          _db,
          uid,
          eval.autoCompleteDates,
          referenceDate: referenceDate,
        );
      }

      final double syncedVal;
      if (eval.isAggregateValue) {
        syncedVal = eval.currentValue;
      } else {
        final countStmt = _db.prepare('''
          SELECT COUNT(*) AS hits
          FROM challenge_daily_progress cdp
          INNER JOIN weekly_challenges wc ON wc.id = cdp.challenge_id
          WHERE cdp.challenge_id = ? AND wc.user_id = ?
            AND cdp.date >= ? AND cdp.date <= ? AND cdp.is_target_hit = 1;
        ''');
        var autoHits = eval.hitDates.length;
        try {
          final res = countStmt.select([challenge.id, uid, startStr, endStr]);
          if (res.isNotEmpty) {
            autoHits = (res.first['hits'] as int?) ?? eval.hitDates.length;
          }
        } finally {
          countStmt.dispose();
        }
        syncedVal = autoHits.toDouble();
      }

      final isDone = syncedVal >= challenge.targetValue;
      final nextStatus = isDone
          ? ChallengeStatus.completed
          : (challenge.status == ChallengeStatus.completed
              ? ChallengeStatus.active
              : challenge.status);
      final preservedCompletedAt = isDone
          ? (challenge.completedAt ?? referenceDate ?? DateTime.now())
          : null;

      if (syncedVal != challenge.currentValue ||
          nextStatus != challenge.status) {
        updateChallengeProgress(
          challenge.id,
          syncedVal,
          status: nextStatus,
          completedAt: preservedCompletedAt,
          userId: uid,
        );
      }
      if (manageTransaction) {
        _db.execute('COMMIT;');
      }
      return (
        syncedValue: syncedVal,
        dayCompletionsUpdated: dayCompletionsUpdated,
      );
    } catch (_) {
      if (manageTransaction) {
        try {
          _db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in ChallengesDao transaction',
            name: 'ChallengesDao',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
      }
      rethrow;
    }
  }

  /// Coalesced Deficit Mining Query executing in under 2.5ms over local indexes.
  MinedDeficitMetrics mineDeficitMetrics({
    String? userId,
    required double proteinTargetG,
    DateTime? referenceDate,
  }) {
    final uid = userId ?? effectiveUserId;
    final now = referenceDate ?? DateTime.now();
    final sevenDaysAgo = DateTime(now.year, now.month, now.day - 7);
    final startDateStr = _formatLocalDate(sevenDaysAgo);
    final endDateStr = _formatLocalDate(now);

    // 1. Coalesced food log analysis
    final foodStmt = _db.prepare('''
      SELECT 
        COUNT(CASE WHEN daily_protein >= ? THEN 1 END) AS protein_hit_days,
        AVG(daily_fiber) AS avg_fiber_g,
        COUNT(CASE WHEN has_produce = 1 THEN 1 END) AS produce_days,
        COUNT(*) AS total_logged_days
      FROM (
        SELECT 
          date,
          SUM(protein) AS daily_protein,
          SUM(fiber) AS daily_fiber,
          MAX(CASE WHEN food_name LIKE '%apple%' OR food_name LIKE '%banana%' OR food_name LIKE '%orange%' 
                    OR food_name LIKE '%spinach%' OR food_name LIKE '%broccoli%' OR food_name LIKE '%salad%' 
                    OR food_name LIKE '%fruit%' OR food_name LIKE '%vegetable%' THEN 1 ELSE 0 END) AS has_produce
        FROM food_logs
        WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        GROUP BY date
      );
    ''');

    int proteinHitDays = 0;
    double avgFiberG = 25.0;
    int produceDays = 0;
    int totalLoggedDays = 0;

    try {
      final rows =
          foodStmt.select([proteinTargetG, uid, startDateStr, endDateStr]);
      if (rows.isNotEmpty) {
        final r = rows.first;
        proteinHitDays = (r['protein_hit_days'] as int?) ?? 0;
        avgFiberG = (r['avg_fiber_g'] as num?)?.toDouble() ?? 25.0;
        produceDays = (r['produce_days'] as int?) ?? 0;
        totalLoggedDays = (r['total_logged_days'] as int?) ?? 0;
      }
    } finally {
      foodStmt.dispose();
    }

    // 2. Weigh-in cadence
    final weightStmt = _db.prepare('''
      SELECT COUNT(*) AS weigh_ins
      FROM weight_logs
      WHERE user_id = ? AND date >= ? AND date <= ?;
    ''');
    int weighIns = 0;
    try {
      final rows = weightStmt.select([uid, startDateStr, endDateStr]);
      if (rows.isNotEmpty) {
        weighIns = (rows.first['weigh_ins'] as int?) ?? 0;
      }
    } finally {
      weightStmt.dispose();
    }

    // 3. Hydration logs average
    final waterStmt = _db.prepare('''
      SELECT AVG(daily_water) AS avg_water
      FROM (
        SELECT date, SUM(amount_ml) AS daily_water
        FROM water_logs
        WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        GROUP BY date
      );
    ''');
    int avgWater = 0;
    try {
      final rows = waterStmt.select([uid, startDateStr, endDateStr]);
      if (rows.isNotEmpty && rows.first['avg_water'] != null) {
        avgWater = (rows.first['avg_water'] as num).toInt();
      }
    } finally {
      waterStmt.dispose();
    }

    return MinedDeficitMetrics(
      totalLoggedDays: totalLoggedDays,
      proteinHitDays: proteinHitDays,
      avgFiberG: avgFiberG,
      produceDays: produceDays,
      weighInDays: weighIns,
      avgHydrationMl: avgWater,
    );
  }

  /// Returns a 7-element boolean list indicating whether each day in [weekStart..weekStart+6]
  /// met the challenge target (from `challenge_daily_progress` or `food_logs` for proteinVolume).
  List<bool> getDailyCompletionDots(
    WeeklyChallengeModel challenge, {
    double? proteinTargetG,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final start = DateTime(
      challenge.weekStartDate.year,
      challenge.weekStartDate.month,
      challenge.weekStartDate.day,
    );
    final hitSet = <String>{};

    if (challenge.type == ChallengeType.proteinVolume) {
      final dailyFloor =
          ((proteinTargetG ?? (challenge.targetValue / 7.0)) * 0.85)
              .clamp(40.0, 300.0);
      final endStr = _formatLocalDate(challenge.weekEndDate);
      final startStr = _formatLocalDate(start);
      final stmt = _db.prepare('''
        SELECT date FROM food_logs
        WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        GROUP BY date HAVING SUM(protein) >= ?;
      ''');
      try {
        for (final row in stmt.select([uid, startStr, endStr, dailyFloor])) {
          final d = row['date'] as String?;
          if (d != null) hitSet.add(d);
        }
      } finally {
        stmt.dispose();
      }
    } else {
      final stmt = _db.prepare('''
        SELECT cdp.date
        FROM challenge_daily_progress cdp
        INNER JOIN weekly_challenges wc ON wc.id = cdp.challenge_id
        WHERE cdp.challenge_id = ? AND wc.user_id = ? AND cdp.is_target_hit = 1;
      ''');
      try {
        for (final row in stmt.select([challenge.id, uid])) {
          final d = row['date'] as String?;
          if (d != null) hitSet.add(d);
        }
      } finally {
        stmt.dispose();
      }
    }

    return List<bool>.generate(7, (i) {
      final d = DateTime(start.year, start.month, start.day + i);
      final dStr =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      return hitSet.contains(dStr);
    });
  }

  /// Full-spectrum V2 deficit mining across all 6 tables with >=75% sparse
  /// micronutrient coverage gating and expanded Indian/global produce taxonomy.
  MinedDeficitMetricsV2 mineDeficitMetricsV2({
    String? userId,
    required double proteinTargetG,
    double weightKg = 70.0,
    bool isFemale = false,
    DateTime? referenceDate,
  }) {
    return DeficitMiningV2.mine(
      _db,
      userId: userId ?? effectiveUserId,
      proteinTargetG: proteinTargetG,
      weightKg: weightKg,
      isFemale: isFemale,
      referenceDate: referenceDate,
    );
  }
}
