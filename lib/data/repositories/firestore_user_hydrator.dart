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
      final remappedFoodIds = _hydrateCustomFoods(
        db,
        snapshot.customFoods,
        userId: dbUid,
      );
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
          final recipe = BackupCodec.recipeFromMap(m);
          final remappedIngredients = recipe.ingredients
              .map(
                (ing) => ing.copyWith(
                  foodId: remappedFoodIds[ing.foodId] ?? ing.foodId,
                ),
              )
              .toList(growable: false);
          db.recipesDao.upsertRecipe(
            recipe.copyWith(ingredients: remappedIngredients),
            userId: dbUid,
            manageTransaction: false,
          );
        }
      }

      for (final m in snapshot.repeatItems) {
        if (m['id'] is String && m['food_name'] is String) {
          final item = BackupCodec.repeatItemFromMap(m);
          final mappedFoodId = remappedFoodIds[item.foodId];
          db.diaryToolsDao.upsertRepeatItem(
            mappedFoodId != null ? item.copyWith(foodId: mappedFoodId) : item,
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
    List<Map<String, dynamic>> rawFoods, {
    required String userId,
  }) {
    const minSafeCustomId = -1000000000;
    // Scan ALL negative food IDs globally (foods.id is a shared PRIMARY KEY
    // across tenants) so hydrating Alice never collides with Bob's row at id = -2.
    final allCustomRows = db.rawDb.select(
      'SELECT id, uuid, created_by_user_id FROM foods WHERE id < 0;',
    );
    final existingIdByUuid = <String, int>{};
    final existingOwnerById = <int, String?>{};
    final existingUuidById = <int, String>{};
    var nextSafeNegativeId = -1;
    for (final row in allCustomRows) {
      final id = row['id'] as int;
      final uuid = row['uuid'] as String? ?? '';
      final owner = row['created_by_user_id'] as String?;
      existingOwnerById[id] = owner;
      existingUuidById[id] = uuid;
      if (uuid.isNotEmpty && (owner == null || owner == userId)) {
        existingIdByUuid[uuid] = id;
      }
      if (id >= minSafeCustomId && id <= nextSafeNegativeId) {
        nextSafeNegativeId = id - 1;
      }
    }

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
      final existingIdForUuid = cf.uuid.isNotEmpty
          ? existingIdByUuid[cf.uuid]
          : null;
      final existingOwner = existingOwnerById[cf.id];
      final collidesWithOtherRow =
          existingUuidById.containsKey(cf.id) &&
          (existingUuidById[cf.id] != cf.uuid ||
              (existingOwner != null && existingOwner != userId));
      final int assignedId;
      if (existingIdForUuid != null) {
        assignedId = existingIdForUuid;
      } else if (cf.id >= 0 ||
          cf.id < minSafeCustomId ||
          collidesWithOtherRow) {
        assignedId = nextSafeNegativeId--;
      } else {
        assignedId = cf.id;
      }
      if (assignedId != cf.id) {
        remappedFoodIds[cf.id] = assignedId;
      }
      final safeUuid = cf.uuid.startsWith('custom_')
          ? cf.uuid
          : 'custom_cloud_${assignedId.abs()}';
      existingIdByUuid[safeUuid] = assignedId;
      existingUuidById[assignedId] = safeUuid;
      existingOwnerById[assignedId] = userId;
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
        userId: userId,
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
        // Merge remote food logs by sync_uuid (falling back to legacy composite
        // key for pre-v10 cloud docs) and suppress locally deleted tombstones
        // so offline deletes never resurrect on pull-before-push hydration.
        final existing = db.foodDao.getFoodLogsForDate(dateStr, userId: dbUid);
        final deletedUuids = db.foodDao.getDeletedFoodLogSyncUuidsForDate(
          dateStr,
          userId: dbUid,
        );
        final existingByUuid = <String, FoodLogEntry>{
          for (final e in existing)
            if (e.syncUuid != null && e.syncUuid!.isNotEmpty) e.syncUuid!: e,
        };
        final existingLegacyKeys = <String>{
          for (final e in existing)
            '${e.foodId}|${e.loggedAt.toUtc().toIso8601String()}|${e.gramWeight.toStringAsFixed(2)}',
        };
        for (final item in rawFoodLogs) {
          if (item is Map<String, dynamic>) {
            final entry = BackupCodec.foodLogFromMap(item);
            final remapped = remappedFoodIds[entry.foodId];
            final effectiveEntry = remapped != null
                ? entry.copyWith(foodId: remapped)
                : entry;
            final uuid = effectiveEntry.syncUuid;
            if (uuid != null && uuid.isNotEmpty) {
              if (deletedUuids.contains(uuid)) continue;
              final localMatch = existingByUuid[uuid];
              if (localMatch != null) {
                final remoteUpdated = effectiveEntry.updatedAt;
                final localUpdated = localMatch.updatedAt;
                if (remoteUpdated != null &&
                    (localUpdated == null ||
                        remoteUpdated.isAfter(localUpdated)) &&
                    localMatch.id != null) {
                  db.foodDao.restoreFoodLog(
                    effectiveEntry.copyWith(id: localMatch.id),
                    userId: dbUid,
                  );
                }
                continue;
              }
              existingByUuid[uuid] = effectiveEntry;
              db.foodDao.insertFoodLog(effectiveEntry, userId: dbUid);
              continue;
            }
            final key =
                '${effectiveEntry.foodId}|${effectiveEntry.loggedAt.toUtc().toIso8601String()}|${effectiveEntry.gramWeight.toStringAsFixed(2)}';
            if (existingLegacyKeys.add(key)) {
              db.foodDao.insertFoodLog(effectiveEntry, userId: dbUid);
            }
          }
        }
      }

      final rawWaterLogs = bucket['waterLogs'];
      if (rawWaterLogs is List) {
        final bucketDate = DateTime.tryParse(dateStr);
        if (bucketDate != null) {
          // Merge remote water logs by sync_uuid (falling back to (loggedAt, amountMl))
          // so offline taps survive pull-before-push hydration without duplication.
          final existingWater = db.waterDao.getWaterEntriesForDate(
            bucketDate,
            userId: dbUid,
          );
          final deletedWaterUuids = db.waterDao.getDeletedWaterSyncUuidsForDate(
            dateStr,
            userId: dbUid,
          );
          final existingUuids = <String>{
            for (final w in existingWater)
              if (w.syncUuid != null && w.syncUuid!.isNotEmpty) w.syncUuid!,
          };
          final existingKeys = <String>{
            for (final w in existingWater)
              '${w.loggedAt.toUtc().toIso8601String()}|${w.amountMl}',
          };
          for (final item in rawWaterLogs) {
            if (item is Map<String, dynamic>) {
              final amount = (item['amount_ml'] as num?)?.round();
              if (amount == null || amount <= 0 || amount > 10000) continue;
              final loggedAt =
                  DateTime.tryParse(item['logged_at']?.toString() ?? '') ??
                  bucketDate;
              final remoteUuid =
                  item['sync_uuid'] is String &&
                      (item['sync_uuid'] as String).isNotEmpty
                  ? item['sync_uuid'] as String
                  : null;
              final remoteUpdated = item['updated_at'] != null
                  ? DateTime.tryParse(item['updated_at'].toString())
                  : null;
              if (remoteUuid != null) {
                if (deletedWaterUuids.contains(remoteUuid)) continue;
                if (!existingUuids.add(remoteUuid)) continue;
                db.waterDao.logWater(
                  amount,
                  date: bucketDate,
                  loggedAt: loggedAt,
                  userId: dbUid,
                  syncUuid: remoteUuid,
                  updatedAt: remoteUpdated,
                );
                continue;
              }
              final key = '${loggedAt.toUtc().toIso8601String()}|$amount';
              if (existingKeys.add(key)) {
                db.waterDao.logWater(
                  amount,
                  date: bucketDate,
                  loggedAt: loggedAt,
                  userId: dbUid,
                );
              }
            }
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
