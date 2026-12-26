import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/data/utils/csv_sanitizer.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/notification_preferences.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Repository encapsulating backup encoding, atomic database restoration,
/// CSV/JSON exports, and temporary export file persistence.
class BackupExportRepository {
  const BackupExportRepository._();

  /// Explicit allowlist of user preference keys permitted during backup restore.
  /// Internal/security keys (`bundled_catalog_version`, `gemini_api_key`,
  /// `*seed*`, `*catalog*`, etc.) are never restored from untrusted archives.
  static const Set<String> restorableSettingKeys = {
    'active_coaching_program',
    'auto_expand_meals',
    'challenges_extreme_wildcards_enabled',
    'default_oil_modifier',
    'default_portion_unit',
    'dietary_preference',
    'exp_step_prior_enabled',
    'expenditure_sensitivity',
    'goal_started_at',
    'hc_sync_enabled',
    'hc_trailing_days',
    'hc_write_nutrition',
    'last_diet_break_at',
    'last_refeed_at',
    'onboarding_completed',
    'onboarding_step',
    'onboarding_workout_days',
    'retired_challenge_templates',
    'sound_effects_enabled',
    'theme_mode',
    'show_empty_hours',
    'staple_preference',
    'strategy_program_finalized',
    'unit_system',
  };

  /// Returns true when [key] is allowed to be written from a restored backup.
  static bool isRestorableSettingKey(String key) {
    final normalized = key.trim();
    if (normalized.isEmpty) return false;
    final lower = normalized.toLowerCase();
    if (lower.contains('seed') ||
        lower.contains('catalog') ||
        lower.contains('api_key') ||
        lower.contains('token') ||
        lower.contains('secret')) {
      return false;
    }
    if (restorableSettingKeys.contains(normalized)) return true;
    if (NotificationPreferences.allSettingKeys.contains(normalized)) {
      return true;
    }
    if (normalized.startsWith('day_note:') && normalized.length <= 32) {
      return true;
    }
    return false;
  }

  /// Loads summary counts for the Data & Export overview card via SQL COUNT(*).
  static ({int foodCatalogCount, int totalFoodLogs, int totalWeightLogs})
  loadStorageStats(AppDatabase db) {
    return (
      foodCatalogCount: db.getFoodCount(),
      totalFoodLogs: db.foodDao.countFoodLogs(),
      totalWeightLogs: db.getAllWeightLogs().length,
    );
  }

  /// Exports a full v8 backup JSON string directly from [db] and [profile].
  static String exportFullBackupJson(AppDatabase db, UserProfile profile) {
    final foodLogs = db.getAllFoodLogs();
    final weightLogs = db.getAllWeightLogs();
    final workoutSessions = db.getAllWorkoutSessions();
    final expenditureHistory = db.expenditureDao.getExpenditureHistory();
    final coachingCheckIns = db.getCoachingCheckIns();
    final dayCompletions = db.expenditureDao.getDayCompletions();
    final appSettings = <String, String>{
      for (final entry in db.getAllSettings().entries)
        if (isRestorableSettingKey(entry.key)) entry.key: entry.value,
    };
    final bodyMeasurements = db.bodyMeasurementsDao.getRecentMeasurements(
      limit: null,
    );
    final weeklyChallenges = [
      ...db.challengesDao.getActiveChallenges(),
      ...db.challengesDao.getChallengeHistory(limit: null),
    ];
    final waterLogs = db.waterDao.getAllWaterLogs();
    final fastingSessions = db.fastingDao.getRecentFasts(limit: null);
    final customRecipes = db.recipesDao.getAllRecipes();
    final repeatItems = db.diaryToolsDao.getAllRepeatItems();
    final dayNotes = db.diaryToolsDao.getAllDayNotes();
    final microGoals = db.diaryToolsDao.getCustomMicroGoals();
    final dailyBiometrics = db.biometricsDao.getStepsRange(
      '0000-01-01',
      '9999-12-31',
    );
    final customFoods = db.foodDao.getCustomFoods();

    return BackupCodec.encodeBackup(
      profile: profile,
      foodLogs: foodLogs,
      weightLogs: weightLogs,
      workoutSessions: workoutSessions,
      expenditureHistory: expenditureHistory,
      coachingCheckIns: coachingCheckIns,
      dayCompletions: dayCompletions,
      appSettings: appSettings,
      bodyMeasurements: bodyMeasurements,
      weeklyChallenges: weeklyChallenges,
      waterLogs: waterLogs,
      fastingSessions: fastingSessions,
      customRecipes: customRecipes,
      repeatItems: repeatItems,
      dayNotes: dayNotes,
      microGoals: microGoals,
      dailyBiometrics: dailyBiometrics,
      customFoods: customFoods,
    );
  }

  /// Exports food logs as a JSON backup payload.
  static String exportFoodLogsJson(AppDatabase db, UserProfile profile) {
    final foodLogs = db.getAllFoodLogs();
    return BackupCodec.encodeBackup(
      profile: profile,
      foodLogs: foodLogs,
      weightLogs: const [],
    );
  }

  /// Exports chronological scale weight logs as sanitized CSV.
  static String exportWeightLogsCsv(AppDatabase db) {
    final logs = db.getAllWeightLogs();
    final buffer = StringBuffer();
    buffer.writeln('Date,Weight_kg,Notes');
    for (final entry in logs) {
      final safeDate = CsvSanitizer.sanitize(
        BackupCodec.formatLocalDate(entry.date),
      );
      final safeWeight = entry.weightKg.toString();
      final safeNote = CsvSanitizer.sanitize(entry.note ?? '');
      buffer.writeln('$safeDate,$safeWeight,$safeNote');
    }
    return buffer.toString();
  }

  /// Exports food logs as sanitized CSV.
  static String exportFoodLogsCsv(AppDatabase db) {
    final logs = db.getAllFoodLogs();
    final buffer = StringBuffer();
    buffer.writeln(
      'Date,MealType,FoodName,Grams,Calories,Protein_g,Carbs_g,Fat_g,Fiber_g',
    );
    for (final entry in logs) {
      final safeDate = CsvSanitizer.sanitize(
        entry.date.isNotEmpty
            ? entry.date
            : BackupCodec.formatLocalDate(entry.loggedAt),
      );
      final safeMeal = CsvSanitizer.sanitize(entry.mealType.name);
      final safeName = CsvSanitizer.sanitize(entry.foodName);
      buffer.writeln(
        '$safeDate,$safeMeal,$safeName,'
        '${entry.gramWeight.toStringAsFixed(1)},'
        '${entry.calories.toStringAsFixed(1)},'
        '${entry.protein.toStringAsFixed(1)},'
        '${entry.carbs.toStringAsFixed(1)},'
        '${entry.fat.toStringAsFixed(1)},'
        '${entry.fiber.toStringAsFixed(1)}',
      );
    }
    return buffer.toString();
  }

  /// Restores [decoded] backup entries into [db] atomically for [userId]
  /// (defaults to `db.currentUserId`).
  static void restoreBackupIntoDatabase(
    AppDatabase db,
    DecodedBackup decoded, {
    String? userId,
  }) {
    final uid = userId ?? db.currentUserId;
    db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      if (decoded.profile != null) {
        db.profileDao.saveUserProfile(decoded.profile!, userId: uid);
      }

      // Enforce custom foods stay strictly in the safe negative ID namespace
      // so user backups can NEVER overwrite bundled catalog rows (id > 0),
      // wrap int64 bounds, or forge verified catalog/tag status.
      const minSafeCustomId = -1000000000;
      final existingRows = db.rawDb.select(
        'SELECT id, uuid, created_by_user_id FROM foods WHERE id < 0;',
      );
      final ownerById = <int, String?>{};
      final uuidById = <int, String>{};
      var nextSafeNegativeId = -1;
      for (final r in existingRows) {
        final id = (r['id'] as num?)?.toInt();
        if (id == null) continue;
        ownerById[id] = r['created_by_user_id'] as String?;
        uuidById[id] = (r['uuid'] as String?) ?? '';
        if (id >= minSafeCustomId && id <= nextSafeNegativeId) {
          nextSafeNegativeId = id - 1;
        }
      }
      for (final cf in decoded.customFoods) {
        if (cf.id < 0 &&
            cf.id >= minSafeCustomId &&
            cf.id <= nextSafeNegativeId) {
          nextSafeNegativeId = cf.id - 1;
        }
      }
      final remappedFoodIds = <int, int>{};
      for (final cf in decoded.customFoods) {
        final existingOwner = ownerById[cf.id];
        final existingUuid = uuidById[cf.id];
        final hasCollision =
            cf.id < 0 &&
            ownerById.containsKey(cf.id) &&
            ((existingOwner != null && existingOwner != uid) ||
                (existingUuid != null &&
                    existingUuid.isNotEmpty &&
                    cf.uuid.isNotEmpty &&
                    existingUuid != cf.uuid));
        final needsRemap =
            cf.id >= 0 || cf.id < minSafeCustomId || hasCollision;
        final assignedId = needsRemap ? nextSafeNegativeId-- : cf.id;
        if (needsRemap) {
          remappedFoodIds[cf.id] = assignedId;
        }
        ownerById[assignedId] = uid;
        final safeUuid = cf.uuid.startsWith('custom_')
            ? cf.uuid
            : 'custom_restored_${assignedId.abs()}';
        uuidById[assignedId] = safeUuid;
        db.foodDao.insertFood(
          FoodItem(
            id: assignedId,
            uuid: safeUuid,
            name: cf.name,
            category: cf.category,
            region: cf.region,
            caloriesPer100g: cf.caloriesPer100g,
            proteinPer100g: cf.proteinPer100g,
            carbsPer100g: cf.carbsPer100g,
            fatPer100g: cf.fatPer100g,
            fiberPer100g: cf.fiberPer100g,
            iconSvg: cf.iconSvg,
            source: cf.source,
            aliases: cf.aliases,
            isVerified: false,
            dietTags: cf.dietTags,
            allergenTags: cf.allergenTags,
            tagsVerified: 0,
            isSingleIngredient: cf.isSingleIngredient == 1 ? 1 : 0,
          ),
          userId: uid,
        );
      }

      for (final w in decoded.weightLogs) {
        final dateStr = BackupCodec.formatLocalDate(w.date);
        db.weightDao.insertWeightLog(
          dateStr,
          w.weightKg,
          w.note,
          userId: uid,
          source: w.source,
        );
      }

      for (final f in decoded.foodLogs) {
        final remapped = remappedFoodIds[f.foodId];
        db.foodDao.restoreFoodLog(
          remapped != null ? f.copyWith(foodId: remapped) : f,
          userId: uid,
        );
      }

      if (decoded.workoutSessions.isNotEmpty) {
        db.workoutDao.insertWorkoutSessions(
          decoded.workoutSessions,
          userId: uid,
          manageTransaction: false,
        );
      }

      if (decoded.expenditureHistory.isNotEmpty) {
        db.expenditureDao.saveExpenditures(
          decoded.expenditureHistory,
          userId: uid,
          manageTransaction: false,
        );
      }

      for (final c in decoded.coachingCheckIns) {
        db.insertCoachingCheckIn(c, userId: uid);
      }

      decoded.dayCompletions.forEach((date, isComplete) {
        db.expenditureDao.setDayComplete(date, isComplete, userId: uid);
      });

      decoded.appSettings.forEach((k, v) {
        if (isRestorableSettingKey(k)) {
          db.settingsDao.setSetting(k, v, userId: uid);
        }
      });

      for (final bm in decoded.bodyMeasurements) {
        db.bodyMeasurementsDao.upsertMeasurement(bm, userId: uid);
      }

      for (final ch in decoded.weeklyChallenges) {
        db.challengesDao.upsertChallenge(ch, userId: uid);
      }

      final restoredWaterDates = <String>{};
      for (final w in decoded.waterLogs) {
        if (restoredWaterDates.add(w.date)) {
          final parsedDate = DateTime.tryParse(w.date);
          if (parsedDate != null) {
            db.waterDao.clearDayWater(
              parsedDate,
              userId: uid,
              hardDelete: true,
            );
          }
        }
      }
      for (final w in decoded.waterLogs) {
        db.waterDao.logWater(
          w.amountMl,
          date: DateTime.tryParse(w.date),
          userId: uid,
          loggedAt: w.loggedAt,
          syncUuid: w.syncUuid,
          updatedAt: w.updatedAt,
        );
      }

      for (final fs in decoded.fastingSessions) {
        db.fastingDao.upsertFastingSession(fs, userId: uid);
      }

      for (final rec in decoded.customRecipes) {
        final remappedIngredients = rec.ingredients
            .map(
              (ing) => ing.copyWith(
                foodId: remappedFoodIds[ing.foodId] ?? ing.foodId,
              ),
            )
            .toList(growable: false);
        db.recipesDao.upsertRecipe(
          rec.copyWith(ingredients: remappedIngredients),
          userId: uid,
          manageTransaction: false,
        );
      }

      for (final rep in decoded.repeatItems) {
        final mappedFoodId = remappedFoodIds[rep.foodId];
        db.diaryToolsDao.upsertRepeatItem(
          mappedFoodId != null ? rep.copyWith(foodId: mappedFoodId) : rep,
          userId: uid,
        );
      }

      for (final entry in decoded.dayNotes.entries) {
        db.diaryToolsDao.saveDayNote(entry.key, entry.value, userId: uid);
      }

      for (final mg in decoded.microGoals.entries) {
        db.diaryToolsDao.setCustomMicroGoal(mg.key, mg.value, userId: uid);
      }

      if (decoded.dailyBiometrics.isNotEmpty) {
        db.biometricsDao.upsertDailyStepsBatch(
          decoded.dailyBiometrics
              .map(
                (b) => (date: b.date, steps: b.steps, stepSource: b.stepSource),
              )
              .toList(),
          userId: uid,
          manageTransaction: false,
        );
      }

      db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        db.rawDb.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed during restoreBackupIntoDatabase',
          name: 'BackupExportRepository',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  /// Writes [content] to a temporary file under `sique_exports/` for sharing.
  static Future<File?> saveExportToTempFile(
    String filename,
    String content,
  ) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final exportDir = Directory(p.join(tempDir.path, 'sique_exports'));
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      final file = File(p.join(exportDir.path, filename));
      await file.writeAsString(content, flush: true);
      return file;
    } catch (e, st) {
      developer.log(
        'Failed to save export to file',
        name: 'BackupExportRepository',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }
}
