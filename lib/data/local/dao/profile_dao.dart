import 'dart:developer' as developer;

import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sqlite3/common.dart';

/// Data Access Object managing user profile, account session, and app preferences.
class ProfileDao {
  ProfileDao(this._db,
      {this.userId = 'default_user', String Function()? userIdProvider})
      : _userIdProvider = userIdProvider;

  final CommonDatabase _db;
  String userId;
  String Function()? _userIdProvider;

  set userIdProvider(String Function()? provider) => _userIdProvider = provider;

  /// Active tenant user id for multi-tenant data scoping.
  String get effectiveUserId =>
      _userIdProvider != null ? _userIdProvider!() : userId;

  /// Saves user profile and coaching settings using canonical 29-column upsert (R-01).
  void saveUserProfile(UserProfile profile, {String? userId}) {
    final uid = userId ?? effectiveUserId;

    final stmt = _db.prepare('''
      INSERT INTO user_profile (
        id, user_id, name, current_weight, target_weight, height_cm, age, date_of_birth,
        is_male, goal_type, program_mode, weekly_rate,
        protein_preference, calorie_floor, baseline_expenditure,
        custom_calories, custom_protein, custom_carbs, custom_fat,
        diet_type, calorie_floor_type, lifting_experience, cardio_experience,
        body_fat_range, weight_history_max, distribution_mode,
        recent_weight_trend, exercise_frequency, daily_activity,
        reverse_diet_pacing, is_in_diet_break, daily_water_target_ml,
        default_fasting_protocol, peri_workout_timing_enabled, neck_circumference_cm,
        allergies
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        current_weight = excluded.current_weight,
        target_weight = excluded.target_weight,
        height_cm = excluded.height_cm,
        age = excluded.age,
        date_of_birth = excluded.date_of_birth,
        is_male = excluded.is_male,
        goal_type = excluded.goal_type,
        program_mode = excluded.program_mode,
        weekly_rate = excluded.weekly_rate,
        protein_preference = excluded.protein_preference,
        calorie_floor = excluded.calorie_floor,
        baseline_expenditure = excluded.baseline_expenditure,
        custom_calories = excluded.custom_calories,
        custom_protein = excluded.custom_protein,
        custom_carbs = excluded.custom_carbs,
        custom_fat = excluded.custom_fat,
        diet_type = excluded.diet_type,
        calorie_floor_type = excluded.calorie_floor_type,
        lifting_experience = excluded.lifting_experience,
        cardio_experience = excluded.cardio_experience,
        body_fat_range = excluded.body_fat_range,
        weight_history_max = excluded.weight_history_max,
        distribution_mode = excluded.distribution_mode,
        recent_weight_trend = excluded.recent_weight_trend,
        exercise_frequency = excluded.exercise_frequency,
        daily_activity = excluded.daily_activity,
        reverse_diet_pacing = excluded.reverse_diet_pacing,
        is_in_diet_break = excluded.is_in_diet_break,
        daily_water_target_ml = excluded.daily_water_target_ml,
        default_fasting_protocol = excluded.default_fasting_protocol,
        peri_workout_timing_enabled = excluded.peri_workout_timing_enabled,
        neck_circumference_cm = excluded.neck_circumference_cm,
        allergies = excluded.allergies
      WHERE user_profile.user_id = excluded.user_id;
    ''');

    try {
      stmt.execute([
        profile.id,
        uid,
        profile.name,
        profile.currentWeightKg,
        profile.targetWeightKg,
        profile.heightCm,
        profile.age,
        profile.dateOfBirth,
        profile.isMale ? 1 : 0,
        profile.goalType.name,
        profile.programMode.name,
        profile.weeklyRateOfChangePct,
        profile.proteinPreference.name,
        profile.calorieFloor,
        profile.baselineExpenditureKcal,
        profile.customCalories,
        profile.customProteinGrams,
        profile.customCarbsGrams,
        profile.customFatGrams,
        profile.dietType,
        profile.calorieFloorType,
        profile.liftingExperience,
        profile.cardioExperience,
        profile.bodyFatRange,
        profile.weightHistoryMax,
        profile.distributionMode,
        profile.recentWeightTrend,
        profile.exerciseFrequency,
        profile.dailyActivity,
        profile.reverseDietPacing,
        profile.isInDietBreak ? 1 : 0,
        profile.dailyWaterTargetMl,
        profile.defaultFastingProtocol,
        profile.periWorkoutTimingEnabled ? 1 : 0,
        profile.neckCircumferenceCm,
        UserProfile.serializeAllergiesForDb(profile.allergies),
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves user profile or null if none saved.
  UserProfile? getUserProfile({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      "SELECT * FROM user_profile WHERE user_id = ? OR (id = ? AND user_id = 'default_user') ORDER BY CASE WHEN user_id = ? THEN 0 ELSE 1 END LIMIT 1;",
    );
    try {
      final result = stmt.select([uid, uid, uid]);
      if (result.isEmpty) return null;

      final row = result.first;
      return UserProfile(
        id: row['id'] as String,
        name: row['name'] as String,
        currentWeightKg: (row['current_weight'] as num).toDouble(),
        targetWeightKg: (row['target_weight'] as num).toDouble(),
        heightCm: (row['height_cm'] as num).toDouble(),
        age: row['age'] as int,
        dateOfBirth: row['date_of_birth'] as String?,
        isMale: (row['is_male'] as int) == 1,
        goalType: GoalType.values.firstWhere(
          (g) => g.name == row['goal_type'],
          orElse: () => GoalType.maintenance,
        ),
        programMode: ProgramMode.values.firstWhere(
          (p) => p.name == row['program_mode'],
          orElse: () => ProgramMode.coached,
        ),
        weeklyRateOfChangePct: (row['weekly_rate'] as num).toDouble(),
        proteinPreference: ProteinPreference.values.firstWhere(
          (p) => p.name == row['protein_preference'],
          orElse: () => ProteinPreference.moderate,
        ),
        calorieFloor: (row['calorie_floor'] as num).toDouble(),
        baselineExpenditureKcal:
            (row['baseline_expenditure'] as num).toDouble(),
        customCalories: (row['custom_calories'] as num?)?.toDouble(),
        customProteinGrams: (row['custom_protein'] as num?)?.toDouble(),
        customCarbsGrams: (row['custom_carbs'] as num?)?.toDouble(),
        customFatGrams: (row['custom_fat'] as num?)?.toDouble(),
        dietType: row['diet_type'] as String? ?? 'standard',
        calorieFloorType: row['calorie_floor_type'] as String? ?? 'standard',
        liftingExperience: row['lifting_experience'] as String? ?? 'beginner',
        cardioExperience: row['cardio_experience'] as String? ?? 'beginner',
        bodyFatRange: row['body_fat_range'] as String?,
        weightHistoryMax: (row['weight_history_max'] as num?)?.toDouble(),
        distributionMode: row['distribution_mode'] as String? ?? 'even',
        recentWeightTrend: row['recent_weight_trend'] as String? ?? 'stable',
        exerciseFrequency: row['exercise_frequency'] as String? ?? '1-3',
        dailyActivity: row['daily_activity'] as String? ?? 'moderate',
        reverseDietPacing: row['reverse_diet_pacing'] as String? ?? 'none',
        isInDietBreak: (row['is_in_diet_break'] as int? ?? 0) == 1,
        dailyWaterTargetMl: row['daily_water_target_ml'] as int? ?? 2500,
        defaultFastingProtocol:
            row['default_fasting_protocol'] as String? ?? 'none',
        periWorkoutTimingEnabled:
            (row['peri_workout_timing_enabled'] as int? ?? 0) == 1,
        neckCircumferenceCm: (row['neck_circumference_cm'] as num?)?.toDouble(),
        allergies: UserProfile.parseAllergies(row['allergies']),
      );
    } finally {
      stmt.dispose();
    }
  }

  /// Saves or updates the active user account session in SQLite.
  void saveAccountSession(UserAccount session) {
    final stmt = _db.prepare(
      'INSERT INTO user_account_session (id, google_user_id, display_name, email, photo_url, health_connect_enabled, last_health_sync_time, created_at, updated_at, auth_provider) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(id) DO UPDATE SET google_user_id = excluded.google_user_id, display_name = excluded.display_name, email = excluded.email, photo_url = excluded.photo_url, health_connect_enabled = excluded.health_connect_enabled, last_health_sync_time = excluded.last_health_sync_time, updated_at = excluded.updated_at, auth_provider = excluded.auth_provider;',
    );
    try {
      stmt.execute([
        session.id,
        session.googleUserId,
        session.displayName,
        session.email,
        session.photoUrl,
        session.healthConnectEnabled ? 1 : 0,
        session.lastHealthSyncTime?.toIso8601String(),
        session.createdAt.toIso8601String(),
        session.updatedAt.toIso8601String(),
        session.authProvider.providerId,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves the active user account session, or null if unauthenticated.
  UserAccount? getAccountSession() {
    final stmt = _db.prepare(
      'SELECT id, google_user_id, display_name, email, photo_url, health_connect_enabled, last_health_sync_time, created_at, updated_at, auth_provider FROM user_account_session ORDER BY updated_at DESC LIMIT 1;',
    );
    final ResultSet result;
    try {
      result = stmt.select();
    } finally {
      stmt.dispose();
    }
    if (result.isEmpty) return null;

    final row = result.first;
    final providerId = (row['auth_provider'] as String?) ?? 'google.com';
    final googleUserId = row['google_user_id'] as String;
    final authProvider = (providerId == AuthProviderType.email.providerId ||
            googleUserId.startsWith('email_'))
        ? AuthProviderType.email
        : AuthProviderType.google;

    return UserAccount(
      id: row['id'] as String,
      googleUserId: googleUserId,
      displayName: row['display_name'] as String,
      email: row['email'] as String,
      photoUrl: row['photo_url'] as String?,
      healthConnectEnabled: (row['health_connect_enabled'] as int) == 1,
      lastHealthSyncTime: row['last_health_sync_time'] != null
          ? DateTime.tryParse(row['last_health_sync_time'] as String)
          : null,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now(),
      isAuthenticated: googleUserId.isNotEmpty,
      authProvider: authProvider,
    );
  }

  /// Clears the active user account session upon sign-out.
  void clearAccountSession() {
    final stmt = _db.prepare('DELETE FROM user_account_session;');
    try {
      stmt.execute();
    } finally {
      stmt.dispose();
    }
  }

  void _executeScopedDelete(String table, String targetUserId) {
    final tableExists = _db.select(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?;",
      [table],
    );
    if (tableExists.isEmpty) return;

    final cols = _db
        .select("PRAGMA table_info('$table');")
        .map((r) => (r['name'] as String).toLowerCase())
        .toSet();
    if (!cols.contains('user_id')) return;

    final stmt = _db.prepare('DELETE FROM $table WHERE user_id = ?;');
    try {
      stmt.execute([targetUserId]);
    } finally {
      stmt.dispose();
    }
  }

  void _runWalCheckpointAndVacuum() {
    try {
      _db.execute('PRAGMA wal_checkpoint(TRUNCATE);');
    } catch (e, st) {
      developer.log(
        'wal_checkpoint omitted or unsupported in current environment',
        name: 'ProfileDao',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Wipes all user-generated data specifically for [targetUserId] within an atomic transaction (R-03).
  /// Preserves other tenants, static foods catalog, and seed flags.
  /// Commits, then executes WAL checkpoint and VACUUM outside the open transaction.
  void clearUserData(String targetUserId) {
    _db.execute('BEGIN TRANSACTION;');
    try {
      _executeScopedDelete('food_logs', targetUserId);
      _executeScopedDelete('weight_logs', targetUserId);
      _executeScopedDelete('body_measurements', targetUserId);
      final progressStmt = _db.prepare(
        'DELETE FROM challenge_daily_progress WHERE challenge_id IN (SELECT id FROM weekly_challenges WHERE user_id = ?);',
      );
      try {
        progressStmt.execute([targetUserId]);
      } finally {
        progressStmt.dispose();
      }
      _executeScopedDelete('weekly_challenges', targetUserId);
      final recipeIngStmt = _db.prepare(
        'DELETE FROM recipe_ingredients WHERE recipe_id IN (SELECT id FROM custom_recipes WHERE user_id = ?);',
      );
      try {
        recipeIngStmt.execute([targetUserId]);
      } finally {
        recipeIngStmt.dispose();
      }
      _executeScopedDelete('custom_recipes', targetUserId);
      final hasFoods = _db
          .select(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods';",
          )
          .isNotEmpty;
      final hasPortionUnits = _db
          .select(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'portion_units';",
          )
          .isNotEmpty;
      if (hasFoods && hasPortionUnits) {
        final customPortionStmt = _db.prepare(
          'DELETE FROM portion_units WHERE food_id IN (SELECT id FROM foods WHERE created_by_user_id = ?);',
        );
        try {
          customPortionStmt.execute([targetUserId]);
        } finally {
          customPortionStmt.dispose();
        }
      }
      if (hasFoods) {
        final customFoodStmt = _db.prepare(
          'DELETE FROM foods WHERE created_by_user_id = ?;',
        );
        try {
          customFoodStmt.execute([targetUserId]);
        } finally {
          customFoodStmt.dispose();
        }
      }
      _executeScopedDelete('water_logs', targetUserId);
      _executeScopedDelete('fasting_sessions', targetUserId);
      final profileStmt = _db.prepare(
          "DELETE FROM user_profile WHERE user_id = ? OR (id = ? AND user_id = 'default_user');");
      try {
        profileStmt.execute([targetUserId, targetUserId]);
      } finally {
        profileStmt.dispose();
      }
      _executeScopedDelete('expenditure_history', targetUserId);
      _executeScopedDelete('workout_sessions', targetUserId);
      _executeScopedDelete('coaching_check_ins', targetUserId);
      _executeScopedDelete('day_completions', targetUserId);
      _executeScopedDelete('repeat_items', targetUserId);
      _executeScopedDelete('day_notes', targetUserId);
      _executeScopedDelete('micro_goals', targetUserId);
      _executeScopedDelete('daily_biometrics', targetUserId);

      final escapedUid = targetUserId
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final settingsStmt =
          _db.prepare("DELETE FROM app_settings WHERE key LIKE ? ESCAPE '\\';");
      try {
        settingsStmt.execute(['$escapedUid:%']);
      } finally {
        settingsStmt.dispose();
      }

      final session = getAccountSession();
      if (session != null &&
          (session.id == targetUserId || session.email == targetUserId)) {
        clearAccountSession();
      }

      _db.execute('COMMIT;');
    } catch (e, st) {
      developer.log(
        'Transaction failed during clearUserData; rolling back',
        name: 'ProfileDao',
        error: e,
        stackTrace: st,
      );
      try {
        _db.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed during clearUserData',
          name: 'ProfileDao',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }

    _runWalCheckpointAndVacuum();
  }

  /// Wipes all user-generated data across all tables within an atomic transaction,
  /// commits, then executes WAL checkpoint and VACUUM strictly outside any open transaction.
  /// Preserves static foods catalog seed marker.
  void clearAllData() {
    _db.execute('BEGIN TRANSACTION;');
    try {
      _db.execute('DELETE FROM food_logs;');
      _db.execute('DELETE FROM weight_logs;');
      _db.execute('DELETE FROM body_measurements;');
      _db.execute('DELETE FROM weekly_challenges;');
      _db.execute('DELETE FROM challenge_daily_progress;');
      _db.execute('DELETE FROM recipe_ingredients;');
      _db.execute('DELETE FROM custom_recipes;');
      _db.execute('DELETE FROM water_logs;');
      _db.execute('DELETE FROM fasting_sessions;');
      _db.execute('DELETE FROM user_profile;');
      _db.execute('DELETE FROM expenditure_history;');
      _db.execute('DELETE FROM workout_sessions;');
      _db.execute('DELETE FROM coaching_check_ins;');
      _db.execute('DELETE FROM day_completions;');
      _db.execute('DELETE FROM repeat_items;');
      _db.execute('DELETE FROM day_notes;');
      _db.execute('DELETE FROM micro_goals;');
      _db.execute('DELETE FROM daily_biometrics;');
      final hasFoods = _db
          .select(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
          )
          .isNotEmpty;
      if (hasFoods) {
        _db.execute('DELETE FROM foods WHERE id < 0;');
      }
      final hasPortionUnits = _db
          .select(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'portion_units' LIMIT 1;",
          )
          .isNotEmpty;
      if (hasPortionUnits) {
        _db.execute('DELETE FROM portion_units WHERE food_id < 0;');
      }
      _db.execute('DELETE FROM barcode_cache;');
      _db.execute(
        "DELETE FROM app_settings WHERE key NOT LIKE '%seed%' AND key NOT LIKE '%catalog%';",
      );
      _db.execute('DELETE FROM user_account_session;');
      try {
        _db.execute(
          "DELETE FROM sqlite_sequence WHERE name IN ('food_logs', 'weight_logs', 'body_measurements', 'water_logs', 'fasting_sessions');",
        );
      } on SqliteException catch (e, st) {
        developer.log(
          'sqlite_sequence reset note',
          name: 'ProfileDao',
          error: e,
          stackTrace: st,
        );
      }
      _db.execute('COMMIT;');
    } catch (e, st) {
      developer.log(
        'Transaction failed during clearAllData; executing rollback',
        name: 'ProfileDao',
        error: e,
        stackTrace: st,
      );
      try {
        _db.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed during clearAllData',
          name: 'ProfileDao',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }

    _runWalCheckpointAndVacuum();
  }

  /// Saves date of birth (ISO-8601 yyyy-MM-dd) for a user profile.
  void saveDateOfBirth(String profileId, String dateOfBirth, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    try {
      final stmt = _db.prepare(
        "UPDATE user_profile SET date_of_birth = ? WHERE id = ? AND (user_id = ? OR (id = ? AND user_id = 'default_user'));",
      );
      try {
        stmt.execute([dateOfBirth, profileId, uid, uid]);
      } finally {
        stmt.dispose();
      }
    } on SqliteException catch (e, st) {
      developer.log(
        'Failed to save date_of_birth for profile',
        name: 'ProfileDao',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }

  /// Retrieves date of birth (ISO-8601 yyyy-MM-dd) for a user profile, or null.
  String? getDateOfBirth(String profileId, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    try {
      final stmt = _db.prepare(
        "SELECT date_of_birth FROM user_profile WHERE id = ? AND (user_id = ? OR (id = ? AND user_id = 'default_user')) LIMIT 1;",
      );
      final ResultSet result;
      try {
        result = stmt.select([profileId, uid, uid]);
      } finally {
        stmt.dispose();
      }
      if (result.isEmpty) return null;
      return result.first['date_of_birth'] as String?;
    } on SqliteException catch (e, st) {
      developer.log(
        'Failed to read date_of_birth for profile',
        name: 'ProfileDao',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }
}
