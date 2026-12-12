import 'dart:developer' as developer;

import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/backup_export_repository.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/workout_session.dart';

/// Snapshot container used to hydrate [AppDatabase] from Firestore documents.
class CloudUserSnapshot {
  const CloudUserSnapshot({
    this.rootData,
    this.dailyLogs = const [],
    this.weightLogs = const [],
    this.bodyMeasurements = const [],
    this.checkIns = const [],
    this.weeklyChallenges = const [],
    this.customRecipes = const [],
    this.customFoods = const [],
    this.repeatItems = const [],
    this.microGoals = const [],
  });

  final Map<String, dynamic>? rootData;
  final List<Map<String, dynamic>> dailyLogs;
  final List<Map<String, dynamic>> weightLogs;
  final List<Map<String, dynamic>> bodyMeasurements;
  final List<Map<String, dynamic>> checkIns;
  final List<Map<String, dynamic>> weeklyChallenges;
  final List<Map<String, dynamic>> customRecipes;
  final List<Map<String, dynamic>> customFoods;
  final List<Map<String, dynamic>> repeatItems;
  final List<Map<String, dynamic>> microGoals;

  bool get isEmpty =>
      rootData == null &&
      dailyLogs.isEmpty &&
      weightLogs.isEmpty &&
      bodyMeasurements.isEmpty &&
      checkIns.isEmpty &&
      weeklyChallenges.isEmpty &&
      customRecipes.isEmpty &&
      customFoods.isEmpty &&
      repeatItems.isEmpty &&
      microGoals.isEmpty;
}

/// Atomically hydrates [AppDatabase] from a fetched [CloudUserSnapshot].
class FirestoreUserHydrator {
  const FirestoreUserHydrator._();

  /// Applies [snapshot] into [db] inside a single SQLite transaction.
  /// Enforces negative custom food IDs and [BackupExportRepository.isRestorableSettingKey].
  static void applyCloudSnapshotToDatabase(
    AppDatabase db,
    CloudUserSnapshot snapshot, {
    String? userId,
  }) {
    if (snapshot.isEmpty) return;
    final dbUid = userId ?? db.currentUserId;

    db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      final remappedFoodIds = _hydrateCustomFoods(db, snapshot.customFoods);
      _hydrateRootData(db, snapshot.rootData, dbUid);
      _hydrateDailyLogs(db, snapshot.dailyLogs, remappedFoodIds, dbUid);

      for (final m in snapshot.weightLogs) {
        if (m['date'] is String) {
          final w = BackupCodec.weightFromMap(m);
          final dateStr = BackupCodec.formatLocalDate(w.date);
          db.weightDao.insertWeightLog(
            dateStr,
            w.weightKg,
            w.note,
            userId: dbUid,
            source: w.source,
          );
        }
      }

      for (final m in snapshot.bodyMeasurements) {
        if (m['id'] is String && m['date'] is String) {
          db.bodyMeasurementsDao.upsertMeasurement(
            BackupCodec.bodyMeasurementFromMap(m),
            userId: dbUid,
          );
        }
      }

      for (final m in snapshot.checkIns) {
        if (m['id'] is String) {
          db.insertCoachingCheckIn(CoachingCheckIn.fromJson(m), userId: dbUid);
        }
      }

      for (final m in snapshot.weeklyChallenges) {
        if (m['id'] is String) {
          db.challengesDao.upsertChallenge(
            BackupCodec.challengeFromMap(m),
            userId: dbUid,
          );
        }
      }

      for (final m in snapshot.customRecipes) {
        if (m['id'] is String && m['name'] is String) {
          db.recipesDao.upsertRecipe(
            BackupCodec.recipeFromMap(m),
            userId: dbUid,
            manageTransaction: false,
          );
        }
      }

      for (final m in snapshot.repeatItems) {
        if (m['id'] is String && m['food_name'] is String) {
          db.diaryToolsDao.upsertRepeatItem(
            BackupCodec.repeatItemFromMap(m),
            userId: dbUid,
          );
        }
      }

      for (final m in snapshot.microGoals) {
        final nid = (m['nutrientId'] as num?)?.toInt();
        final target = (m['target'] as num?)?.toDouble();
        if (nid != null &&
            nid > 0 &&
            target != null &&
            target.isFinite &&
            target > 0 &&
            target <= 100000) {
          db.diaryToolsDao.setCustomMicroGoal(nid, target, userId: dbUid);
        }
      }

      db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        db.rawDb.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed during applyCloudSnapshotToDatabase',
          name: 'FirestoreUserHydrator',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  static Map<int, int> _hydrateCustomFoods(
    AppDatabase db,
    List<Map<String, dynamic>> rawFoods,
  ) {
    const minSafeCustomId = -1000000000;
    final existingCustom = db.foodDao.getCustomFoods();
    var nextSafeNegativeId = existingCustom.fold<int>(
          0,
          (minId, f) =>
              (f.id >= minSafeCustomId && f.id < minId) ? f.id : minId,
        ) -
        1;

    final parsedFoods = <FoodItem>[];
    for (final m in rawFoods) {
      if (m['id'] is num) {
        final cf = BackupCodec.foodFromMap(m);
        parsedFoods.add(cf);
        if (cf.id < 0 &&
            cf.id >= minSafeCustomId &&
            cf.id <= nextSafeNegativeId) {
          nextSafeNegativeId = cf.id - 1;
        }
      }
    }

    final remappedFoodIds = <int, int>{};
    for (final cf in parsedFoods) {
      final needsRemap = cf.id >= 0 || cf.id < minSafeCustomId;
      final assignedId = needsRemap ? nextSafeNegativeId-- : cf.id;
      if (needsRemap) {
        remappedFoodIds[cf.id] = assignedId;
      }
      final safeUuid = cf.uuid.startsWith('custom_')
          ? cf.uuid
          : 'custom_cloud_${assignedId.abs()}';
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
          dietTags: null,
          allergenTags: null,
          tagsVerified: 0,
          isSingleIngredient: 0,
        ),
      );
    }
    return remappedFoodIds;
  }

  static void _hydrateRootData(
    AppDatabase db,
    Map<String, dynamic>? rootData,
    String dbUid,
  ) {
    if (rootData == null) return;
    final rawProfile = rootData['profile'];
    if (rawProfile is Map<String, dynamic>) {
      db.profileDao.saveUserProfile(
        BackupCodec.profileFromMap(rawProfile),
        userId: dbUid,
      );
    }

    final rawSettings = rootData['settings'];
    if (rawSettings is Map) {
      rawSettings.forEach((k, v) {
        if (k is String &&
            v is String &&
            BackupExportRepository.isRestorableSettingKey(k)) {
          db.settingsDao.setSetting(k, v, userId: dbUid);
        }
      });
    }

    final onboardingCompleted = rootData['onboardingCompleted'];
    if (onboardingCompleted is bool) {
      db.settingsDao.setSetting(
        'onboarding_completed',
        onboardingCompleted ? 'true' : 'false',
        userId: dbUid,
      );
    }

    final rawProgram = rootData['activeProgram'];
    if (rawProgram is Map<String, dynamic>) {
      db.saveCoachingProgram(
        WeeklyMacroProgram.fromJson(rawProgram),
        userId: dbUid,
      );
    }
  }

  static void _hydrateDailyLogs(
    AppDatabase db,
    List<Map<String, dynamic>> dailyLogs,
    Map<int, int> remappedFoodIds,
    String dbUid,
  ) {
    final stepEntries = <({String date, int steps, String stepSource})>[];
    final workouts = <WorkoutSession>[];

    for (final bucket in dailyLogs) {
      final dateStr = bucket['date'] as String?;
      if (dateStr == null || dateStr.isEmpty) continue;

      final rawFoodLogs = bucket['foodLogs'];
      if (rawFoodLogs is List) {
        final existing = db.foodDao.getFoodLogsForDate(dateStr, userId: dbUid);
        final existingIds =
            existing.map((e) => e.id).whereType<int>().toList(growable: false);
        if (existingIds.isNotEmpty) {
          db.foodDao.deleteFoodLogsBatch(
            existingIds,
            userId: dbUid,
            manageTransaction: false,
          );
        }
        for (final item in rawFoodLogs) {
          if (item is Map<String, dynamic>) {
            final entry = BackupCodec.foodLogFromMap(item);
            final remapped = remappedFoodIds[entry.foodId];
            db.foodDao.insertFoodLog(
              remapped != null ? entry.copyWith(foodId: remapped) : entry,
              userId: dbUid,
            );
          }
        }
      }

      final dayComplete = bucket['dayComplete'];
      if (dayComplete is bool) {
        db.expenditureDao.setDayComplete(dateStr, dayComplete, userId: dbUid);
      }

      final dayNote = bucket['dayNote'];
      if (dayNote is String) {
        db.diaryToolsDao.saveDayNote(dateStr, dayNote.trim(), userId: dbUid);
      } else if (bucket.containsKey('dayNote')) {
        db.diaryToolsDao.saveDayNote(dateStr, '', userId: dbUid);
      }

      final steps = bucket['steps'];
      if (steps is num) {
        stepEntries.add((
          date: dateStr,
          steps: steps.toInt(),
          stepSource: (bucket['stepSource'] as String?) ?? 'cloud',
        ));
      }

      final rawFasts = bucket['fastingSessions'];
      if (rawFasts is List) {
        for (final item in rawFasts) {
          if (item is Map<String, dynamic> && item['id'] is String) {
            db.fastingDao.upsertFastingSession(
              BackupCodec.fastingSessionFromMap(item),
              userId: dbUid,
            );
          }
        }
      }

      final rawWorkouts = bucket['workouts'];
      if (rawWorkouts is List) {
        for (final item in rawWorkouts) {
          if (item is Map<String, dynamic>) {
            workouts.add(WorkoutSession.fromMap(item));
          }
        }
      }
    }

    if (stepEntries.isNotEmpty) {
      db.biometricsDao.upsertDailyStepsBatch(
        stepEntries,
        userId: dbUid,
        manageTransaction: false,
      );
    }
    if (workouts.isNotEmpty) {
      db.workoutDao.insertWorkoutSessions(
        workouts,
        userId: dbUid,
        manageTransaction: false,
      );
    }
  }
}
