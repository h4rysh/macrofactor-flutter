import 'dart:convert';
import 'dart:developer' as developer;
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/sqlite3.dart';

/// Extension on [AppDatabase] providing persistence for Sique coaching programs
/// and weekly metabolic check-in records.
extension AppDatabaseCoachingExtension on AppDatabase {
  static const String _activeProgramKey = 'active_coaching_program';

  /// Saves the active WeeklyMacroProgram as serialized JSON in app_settings.
  void saveCoachingProgram(WeeklyMacroProgram program, {String? userId}) {
    final jsonStr = jsonEncode(program.toJson());
    settingsDao.setSetting(
      _activeProgramKey,
      jsonStr,
      userId: userId ?? currentUserId,
    );
  }

  /// Retrieves the persisted active WeeklyMacroProgram, or null if none saved.
  WeeklyMacroProgram? getCoachingProgram({String? userId}) {
    final jsonStr = settingsDao.getSetting(
      _activeProgramKey,
      '',
      userId: userId ?? currentUserId,
    );
    if (jsonStr.isEmpty) return null;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return WeeklyMacroProgram.fromJson(map);
    } on FormatException catch (e, st) {
      developer.log(
        'Malformed coaching program JSON',
        name: 'AppDatabaseCoaching',
        error: e,
        stackTrace: st,
      );
      return null;
    } on TypeError catch (e, st) {
      developer.log(
        'Coaching program JSON schema mismatch',
        name: 'AppDatabaseCoaching',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Inserts a new coaching check-in record scoped to user_id.
  void insertCoachingCheckIn(CoachingCheckIn checkIn, {String? userId}) {
    final uid = userId ?? currentUserId;
    final stmt = rawDb.prepare('''
      INSERT INTO coaching_check_ins (
        id, user_id, check_in_date, previous_calories, recommended_calories,
        expenditure_kcal, weight_trend_kg, is_accepted, status_note, created_at,
        raw_calorie_delta, damped_calorie_delta, was_clamped, silent_recomp_detected,
        signal_summary_json, applied_modifications_json, previous_program_json,
        previous_profile_json, previous_challenges_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        previous_calories = excluded.previous_calories,
        recommended_calories = excluded.recommended_calories,
        expenditure_kcal = excluded.expenditure_kcal,
        weight_trend_kg = excluded.weight_trend_kg,
        is_accepted = excluded.is_accepted,
        status_note = excluded.status_note,
        raw_calorie_delta = excluded.raw_calorie_delta,
        damped_calorie_delta = excluded.damped_calorie_delta,
        was_clamped = excluded.was_clamped,
        silent_recomp_detected = excluded.silent_recomp_detected,
        signal_summary_json = excluded.signal_summary_json,
        applied_modifications_json = excluded.applied_modifications_json,
        previous_program_json = excluded.previous_program_json,
        previous_profile_json = excluded.previous_profile_json,
        previous_challenges_json = excluded.previous_challenges_json
      WHERE coaching_check_ins.user_id = excluded.user_id;
    ''');

    try {
      stmt.execute([
        checkIn.id,
        uid,
        checkIn.checkInDate.toIso8601String(),
        checkIn.previousCalories,
        checkIn.recommendedCalories,
        checkIn.expenditureKcal,
        checkIn.weightTrendKg,
        checkIn.isAccepted ? 1 : 0,
        checkIn.statusNote,
        checkIn.createdAt.toIso8601String(),
        checkIn.rawCalorieDelta,
        checkIn.dampedCalorieDelta,
        checkIn.wasClamped ? 1 : 0,
        checkIn.silentRecompDetected ? 1 : 0,
        checkIn.signalSummaryJson,
        checkIn.appliedModificationsJson,
        checkIn.previousProgramJson,
        checkIn.previousProfileJson,
        checkIn.previousChallengesJson,
      ]);
    } finally {
      stmt.close();
    }
  }

  /// Deletes a coaching check-in record by [id] scoped to [userId].
  void deleteCoachingCheckIn(String id, {String? userId}) {
    final uid = userId ?? currentUserId;
    final stmt = rawDb.prepare(
      'DELETE FROM coaching_check_ins WHERE id = ? AND user_id = ?;',
    );
    try {
      stmt.execute([id, uid]);
    } finally {
      stmt.close();
    }
  }

  /// Atomically persists a weekly check-in record, updated [nextProgram],
  /// optional [nextProfile], and rolled-over [nextChallenges] scoped to [userId].
  void commitCheckInTransaction({
    required CoachingCheckIn checkIn,
    required WeeklyMacroProgram nextProgram,
    UserProfile? nextProfile,
    List<WeeklyChallengeModel>? nextChallenges,
    bool replaceChallenges = true,
    String? userId,
  }) {
    final uid = userId ?? currentUserId;
    rawDb.execute('BEGIN TRANSACTION;');
    try {
      insertCoachingCheckIn(checkIn, userId: uid);
      saveCoachingProgram(nextProgram, userId: uid);
      if (nextProfile != null) {
        profileDao.saveUserProfile(nextProfile, userId: uid);
      }
      if (replaceChallenges && nextChallenges != null) {
        challengesDao.replaceActiveChallenges(
          nextChallenges,
          archivedAt: checkIn.checkInDate,
          userId: uid,
          manageTransaction: false,
        );
      }
      rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        rawDb.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed in coaching transaction',
          name: 'AppDatabaseCoaching',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  /// Atomically restores [previousProgram], [previousProfile], and
  /// [previousChallenges], discards new-week challenges in [discardChallengeIds],
  /// and deletes [checkInId] scoped to [userId].
  void revertCheckInTransaction({
    required String checkInId,
    required WeeklyMacroProgram previousProgram,
    required UserProfile previousProfile,
    required List<WeeklyChallengeModel> previousChallenges,
    Iterable<String> discardChallengeIds = const [],
    DateTime? discardCreatedAtOrAfter,
    String? userId,
  }) {
    final uid = userId ?? currentUserId;
    rawDb.execute('BEGIN TRANSACTION;');
    try {
      saveCoachingProgram(previousProgram, userId: uid);
      profileDao.saveUserProfile(previousProfile, userId: uid);
      challengesDao.restoreChallengesSnapshot(
        previousChallenges,
        discardChallengeIds: discardChallengeIds,
        discardCreatedAtOrAfter: discardCreatedAtOrAfter,
        userId: uid,
        manageTransaction: false,
      );
      deleteCoachingCheckIn(checkInId, userId: uid);
      rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        rawDb.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed in coaching transaction',
          name: 'AppDatabaseCoaching',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  /// Retrieves all historical coaching check-ins ordered chronologically descending, scoped to user_id.
  List<CoachingCheckIn> getCoachingCheckIns({String? userId}) {
    final uid = userId ?? currentUserId;
    final stmt = rawDb.prepare('''
      SELECT * FROM coaching_check_ins
      WHERE user_id = ?
      ORDER BY check_in_date DESC, created_at DESC;
    ''');
    final ResultSet result;
    try {
      result = stmt.select([uid]);
    } finally {
      stmt.close();
    }

    return result.map((row) {
      return CoachingCheckIn(
        id: row['id'] as String,
        checkInDate:
            DateTime.tryParse(row['check_in_date']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        previousCalories: (row['previous_calories'] as num).toDouble(),
        recommendedCalories: (row['recommended_calories'] as num).toDouble(),
        expenditureKcal: (row['expenditure_kcal'] as num).toDouble(),
        weightTrendKg: (row['weight_trend_kg'] as num).toDouble(),
        isAccepted: (row['is_accepted'] as int) == 1,
        statusNote: row['status_note'] as String? ?? '',
        createdAt:
            DateTime.tryParse(row['created_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        rawCalorieDelta: (row['raw_calorie_delta'] as num?)?.toDouble(),
        dampedCalorieDelta: (row['damped_calorie_delta'] as num?)?.toDouble(),
        wasClamped: (row['was_clamped'] as int? ?? 0) == 1,
        silentRecompDetected: (row['silent_recomp_detected'] as int? ?? 0) == 1,
        signalSummaryJson: row['signal_summary_json'] as String?,
        appliedModificationsJson: row['applied_modifications_json'] as String?,
        previousProgramJson: row['previous_program_json'] as String?,
        previousProfileJson: row['previous_profile_json'] as String?,
        previousChallengesJson: row['previous_challenges_json'] as String?,
      );
    }).toList();
  }
}
