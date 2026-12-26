import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/screens/data_export_screen.dart';

void main() {
  group('BackupCodec Unit & Validation Tests', () {
    const sampleProfile = UserProfile(
      id: 'athlete_001',
      name: 'Rohan Sharma',
      currentWeightKg: 82.5,
      targetWeightKg: 75.0,
      heightCm: 178.0,
      age: 29,
      dateOfBirth: '1997-06-15',
      isMale: true,
      goalType: GoalType.fatLoss,
      programMode: ProgramMode.coached,
      weeklyRateOfChangePct: -0.65,
      proteinPreference: ProteinPreference.high,
      calorieFloor: 1500.0,
      baselineExpenditureKcal: 2550.0,
      dietType: 'pure_veg',
      calorieFloorType: 'standard',
      liftingExperience: 'intermediate',
      cardioExperience: 'beginner',
      bodyFatRange: '18 – 22%',
      weightHistoryMax: 88.0,
      distributionMode: 'shifted',
      recentWeightTrend: 'stable',
      exerciseFrequency: '4',
      dailyActivity: 'moderate',
    );

    final sampleWeight = ScaleWeightEntry(
      date: DateTime(2026, 11, 20),
      weightKg: 82.4,
      note: 'Morning fasted',
      source: 'smart_scale',
    );

    final sampleFood = FoodLogEntry(
      id: 101,
      date: '2026-11-20',
      mealType: MealType.breakfast,
      foodId: 42,
      foodName: 'Paneer Bhurji',
      servingQuantity: 1.5,
      unitName: 'plate',
      gramWeight: 200.0,
      calories: 340.0,
      protein: 24.0,
      carbs: 6.0,
      fat: 22.0,
      fiber: 2.0,
      oilModifier: OilModifier.standard,
      loggedAt: DateTime(2026, 11, 20, 8, 30),
      iconSvg: 'i10.svg',
    );

    final sampleWorkout = WorkoutSession(
      id: 'workout_uuid_101',
      source: 'health_connect',
      title: 'Upper Body Strength',
      startTime: DateTime(2026, 11, 20, 7, 0),
      endTime: DateTime(2026, 11, 20, 8, 15),
      durationMinutes: 75,
      caloriesBurned: 420.0,
      notes: 'Heavy bench press day',
      createdAt: DateTime(2026, 11, 20, 8, 20),
    );

    const sampleExpenditure = ExpenditureRecord(
      date: '2026-11-20',
      expenditureKcal: 2650.0,
      trendWeightKg: 82.1,
      variance: 120.0,
      confidence: 0.88,
    );

    final sampleCheckIn = CoachingCheckIn(
      id: 'checkin_001',
      checkInDate: DateTime(2026, 11, 20),
      previousCalories: 2400.0,
      recommendedCalories: 2350.0,
      expenditureKcal: 2650.0,
      weightTrendKg: -0.4,
      isAccepted: true,
      statusNote: 'Metabolic adaptation on target',
      createdAt: DateTime(2026, 11, 20, 9, 0),
    );

    test(
      'Encodes and decodes full 7-table backup with high fidelity roundtrip',
      () {
        final jsonStr = BackupCodec.encodeBackup(
          profile: sampleProfile,
          foodLogs: [sampleFood],
          weightLogs: [sampleWeight],
          workoutSessions: [sampleWorkout],
          expenditureHistory: [sampleExpenditure],
          coachingCheckIns: [sampleCheckIn],
          dayCompletions: {'2026-11-20': true},
          appSettings: {'staple_preference': 'paneer'},
        );

        expect(jsonStr, contains('"app": "Sique"'));
        expect(jsonStr, contains('"schemaVersion": 8'));
        expect(jsonStr, contains('"Rohan Sharma"'));
        expect(jsonStr, contains('"dateOfBirth": "1997-06-15"'));
        expect(jsonStr, contains('"Paneer Bhurji"'));
        expect(jsonStr, contains('"Upper Body Strength"'));

        final decoded = BackupCodec.decodeAndValidate(jsonStr);

        expect(decoded.schemaVersion, equals(8));
        expect(decoded.profile, isNotNull);
        expect(decoded.profile!.name, equals('Rohan Sharma'));
        expect(decoded.profile!.dateOfBirth, equals('1997-06-15'));
        expect(decoded.profile!.currentWeightKg, equals(82.5));
        expect(decoded.profile!.goalType, equals(GoalType.fatLoss));
        expect(
          decoded.profile!.proteinPreference,
          equals(ProteinPreference.high),
        );

        expect(decoded.weightLogs.length, equals(1));
        expect(decoded.weightLogs.first.weightKg, equals(82.4));
        expect(decoded.weightLogs.first.note, equals('Morning fasted'));
        expect(decoded.weightLogs.first.source, equals('smart_scale'));

        expect(decoded.foodLogs.length, equals(1));
        expect(decoded.foodLogs.first.foodName, equals('Paneer Bhurji'));
        expect(decoded.foodLogs.first.mealType, equals(MealType.breakfast));
        expect(decoded.foodLogs.first.calories, equals(340.0));
        expect(
          decoded.foodLogs.first.oilModifier,
          equals(OilModifier.standard),
        );

        expect(decoded.workoutSessions.length, equals(1));
        expect(
          decoded.workoutSessions.first.title,
          equals('Upper Body Strength'),
        );
        expect(decoded.workoutSessions.first.durationMinutes, equals(75));

        expect(decoded.expenditureHistory.length, equals(1));
        expect(
          decoded.expenditureHistory.first.expenditureKcal,
          equals(2650.0),
        );

        expect(decoded.coachingCheckIns.length, equals(1));
        expect(
          decoded.coachingCheckIns.first.recommendedCalories,
          equals(2350.0),
        );

        expect(decoded.dayCompletions['2026-11-20'], isTrue);
        expect(decoded.appSettings['staple_preference'], equals('paneer'));
      },
    );

    test('Rejects invalid JSON root (non-object)', () {
      expect(
        () => BackupCodec.decodeAndValidate('["not", "an", "object"]'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('root must be a JSON object'),
          ),
        ),
      );
    });

    test('Rejects backup without Sique app signature', () {
      final foreignBackup = json.encode({
        'app': 'CompetitorDiet',
        'schemaVersion': 4,
        'profile': {},
      });

      expect(
        () => BackupCodec.decodeAndValidate(foreignBackup),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('missing Sique app signature'),
          ),
        ),
      );
    });

    test('Rejects incompatible schema version > 8', () {
      final futureBackup = json.encode({
        'app': 'Sique',
        'schemaVersion': 9,
        'profile': {},
      });

      expect(
        () => BackupCodec.decodeAndValidate(futureBackup),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Incompatible backup schema version: 9'),
          ),
        ),
      );
    });

    test('Rejects invalid schema version <= 0 or missing', () {
      final invalidZero = json.encode({'app': 'Sique', 'schemaVersion': 0});

      expect(
        () => BackupCodec.decodeAndValidate(invalidZero),
        throwsA(isA<FormatException>()),
      );

      final missingVersion = json.encode({'app': 'Sique'});

      expect(
        () => BackupCodec.decodeAndValidate(missingVersion),
        throwsA(isA<FormatException>()),
      );
    });

    test('Accepts valid historical schema versions (v1 through v7)', () {
      for (int v = 1; v <= 7; v++) {
        final payload = json.encode({
          'app': 'Sique',
          'schemaVersion': v,
          'profile': {'name': 'Legacy User $v'},
          'weightLogs': [],
          'foodLogs': [],
        });

        final decoded = BackupCodec.decodeAndValidate(payload);
        expect(decoded.schemaVersion, equals(v));
        expect(decoded.profile?.name, equals('Legacy User $v'));
      }
    });

    test('Handles empty and null log arrays gracefully without throwing', () {
      final minimalJson = json.encode({'app': 'Sique', 'schemaVersion': 4});

      final decoded = BackupCodec.decodeAndValidate(minimalJson);
      expect(decoded.schemaVersion, equals(4));
      expect(decoded.profile, isNull);
      expect(decoded.weightLogs, isEmpty);
      expect(decoded.foodLogs, isEmpty);
      expect(decoded.workoutSessions, isEmpty);
      expect(decoded.expenditureHistory, isEmpty);
      expect(decoded.coachingCheckIns, isEmpty);
      expect(decoded.dayCompletions, isEmpty);
      expect(decoded.appSettings, isEmpty);
    });

    test('v7_backup_restores_into_v8', () {
      final v7Payload = json.encode({
        'app': 'Sique',
        'backupVersion': 3,
        'schemaVersion': 7,
        'exportedAt': '2026-11-30T10:00:00.000Z',
        'profile': {
          'id': 'v7_user',
          'name': 'V7 Legacy',
          'currentWeightKg': 76.0,
          'targetWeightKg': 70.0,
          'heightCm': 176.0,
          'age': 30,
          'isMale': true,
          'goalType': 'fatLoss',
          'programMode': 'coached',
          'weeklyRateOfChangePct': -0.5,
          'proteinPreference': 'high',
          'calorieFloor': 1500.0,
          'baselineExpenditureKcal': 2400.0,
        },
        'foodLogs': [],
        'weightLogs': [],
        'coachingCheckIns': [
          {
            'id': 'chk_v7_1',
            'checkInDate': '2026-11-29T08:00:00.000Z',
            'previousCalories': 2100.0,
            'recommendedCalories': 2000.0,
            'expenditureKcal': 2450.0,
            'weightTrendKg': 75.8,
            'isAccepted': true,
            'statusNote': 'On track',
            'createdAt': '2026-11-29T08:05:00.000Z',
          },
        ],
        'weeklyChallenges': [
          {
            'id': 'ch_v7_1',
            'user_id': 'v7_user',
            'type': 'proteinAnchor',
            'title': 'Protein Anchor',
            'description': 'Hit protein target',
            'target_metric': 'days_hit',
            'target_value': 5.0,
            'current_value': 2.0,
            'unit': 'days',
            'status': 'active',
            'week_start_date': '2026-11-24',
            'week_end_date': '2026-11-30',
            'created_at': '2026-11-24T07:00:00.000Z',
          },
        ],
        'customFoods': [
          {
            'id': 91001,
            'uuid': 'custom_v7_1',
            'name': 'Homemade Granola',
            'category': 'Breakfast',
            'region': 'Custom',
            'caloriesPer100g': 450.0,
            'proteinPer100g': 10.0,
            'carbsPer100g': 55.0,
            'fatPer100g': 20.0,
            'fiberPer100g': 7.0,
            'iconSvg': 'i10.svg',
            'source': 'Custom',
            'aliases': 'granola',
            'isVerified': false,
          },
        ],
      });

      final decoded = BackupCodec.decodeAndValidate(v7Payload);
      expect(decoded.schemaVersion, equals(7));
      expect(decoded.profile, isNotNull);
      expect(decoded.profile!.allergies, isEmpty);
      expect(decoded.dailyBiometrics, isEmpty);

      final checkIn = decoded.coachingCheckIns.single;
      expect(checkIn.signalSummaryJson, isNull);
      expect(checkIn.appliedModificationsJson, isNull);
      expect(checkIn.previousProgramJson, isNull);
      expect(checkIn.previousProfileJson, isNull);
      expect(checkIn.previousChallengesJson, isNull);

      final challenge = decoded.weeklyChallenges.single;
      expect(challenge.templateId, isNull);
      expect(challenge.ruleKind, equals('habit'));
      expect(challenge.rulePayload, isNull);
      expect(challenge.hintFoodIds, isNull);
      expect(challenge.isWildcard, isFalse);

      final customFood = decoded.customFoods.single;
      expect(customFood.dietTags, isNull);
      expect(customFood.allergenTags, isNull);
      expect(customFood.tagsVerified, equals(0));
      expect(customFood.isSingleIngredient, equals(0));

      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      DataExportScreen.restoreBackupIntoDatabase(db, decoded);

      final restoredProfile = db.profileDao.getUserProfile();
      expect(restoredProfile, isNotNull);
      expect(restoredProfile!.allergies, isEmpty);

      final restoredChallenges = db.challengesDao.getActiveChallenges();
      expect(restoredChallenges.single.ruleKind, equals('habit'));
      expect(restoredChallenges.single.isWildcard, isFalse);

      // Wave 1b security hardening remaps customFoods with id >= 0 to negative IDs
      // so user backups can never overwrite bundled catalog rows (id > 0).
      final foodRow = db.rawDb.select(
        'SELECT * FROM foods WHERE id < 0 AND name = ?;',
        [customFood.name],
      ).single;
      expect(foodRow['id'] as int, lessThan(0));
      expect(foodRow['diet_tags'], isNull);
      expect(foodRow['allergen_tags'], isNull);
      expect(foodRow['tags_verified'], equals(0));
      expect(foodRow['is_single_ingredient'], equals(0));
    });

    test(
      'v8_backup_round_trip_with_biometrics_allergies_and_rollback_snapshots',
      () {
        final profileV8 = sampleProfile.copyWith(
          allergies: {'nuts', 'dairy', 'shellfish'},
        );

        final checkInV8 = CoachingCheckIn(
          id: 'chk_v8_1',
          checkInDate: DateTime(2026, 12, 6),
          previousCalories: 2200.0,
          recommendedCalories: 2050.0,
          expenditureKcal: 2550.0,
          weightTrendKg: 81.4,
          isAccepted: true,
          statusNote: 'Protein protection + deficit softening applied',
          createdAt: DateTime(2026, 12, 6, 9, 0),
          rawCalorieDelta: -180.0,
          dampedCalorieDelta: -150.0,
          wasClamped: false,
          silentRecompDetected: false,
          signalSummaryJson: '{"avgSteps7":9200,"excludedDays":1}',
          appliedModificationsJson: '{"proteinProtection":true}',
          previousProgramJson: '{"dailyAverageCalories":2200.0}',
          previousProfileJson: '{"weeklyRateOfChangePct":-0.75}',
          previousChallengesJson: '[{"id":"old_ch_1"}]',
        );

        final foodGapChallenge = WeeklyChallengeModel(
          id: 'ch_v8_gap',
          userId: 'athlete_001',
          type: ChallengeType.micronutrientFix,
          title: 'Close Iron Gap',
          description: 'Add 1 serving palak or moong on 4d',
          targetMetric: 'nutrient:1',
          targetValue: 4.0,
          currentValue: 1.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: DateTime(2026, 12, 1),
          weekEndDate: DateTime(2026, 12, 7),
          createdAt: DateTime(2026, 12, 1, 8, 0),
          templateId: 'ng_iron',
          ruleKind: 'food_gap',
          rulePayload: '{"nutrientId":1,"k":1,"minGrams":100}',
          hintFoodIds: const [5251, 8158],
          isWildcard: false,
        );

        final wildcardChallenge = WeeklyChallengeModel(
          id: 'ch_v8_wc',
          userId: 'athlete_001',
          type: ChallengeType.proteinAnchor,
          title: '800 kcal Spike Day',
          description: 'High-protein low-kcal reset day',
          targetMetric: 'single_day',
          targetValue: 1.0,
          currentValue: 0.0,
          unit: 'day',
          status: ChallengeStatus.active,
          weekStartDate: DateTime(2026, 12, 1),
          weekEndDate: DateTime(2026, 12, 7),
          createdAt: DateTime(2026, 12, 1, 8, 0),
          templateId: 'wc_spike_800',
          ruleKind: 'wildcard',
          rulePayload: '{"subtype":"kcal_cap","kcalMin":250,"kcalMax":800}',
          hintFoodIds: const [],
          isWildcard: true,
        );

        final biometrics = [
          DailyBiometricsEntry(
            date: '2026-12-05',
            userId: 'athlete_001',
            steps: 9420,
            stepSource: 'health_connect',
            updatedAt: DateTime.utc(2026, 12, 5, 22, 0),
          ),
          DailyBiometricsEntry(
            date: '2026-12-06',
            userId: 'athlete_001',
            steps: 10850,
            stepSource: 'com.sec.android.app.shealth',
            updatedAt: DateTime.utc(2026, 12, 6, 11, 0),
          ),
        ];

        const customFood = FoodItem(
          id: 92001,
          uuid: 'custom_v8_92001',
          name: 'Custom Protein Oats',
          category: 'Breakfast',
          region: 'Custom',
          caloriesPer100g: 370.0,
          proteinPer100g: 22.0,
          carbsPer100g: 48.0,
          fatPer100g: 8.0,
          fiberPer100g: 6.0,
          iconSvg: 'i10.svg',
          source: 'Custom',
          aliases: 'proats',
          isVerified: false,
        );

        final jsonStr = BackupCodec.encodeBackup(
          profile: profileV8,
          foodLogs: [sampleFood],
          weightLogs: [sampleWeight],
          coachingCheckIns: [checkInV8],
          weeklyChallenges: [foodGapChallenge, wildcardChallenge],
          dailyBiometrics: biometrics,
          customFoods: const [customFood],
        );

        final decoded = BackupCodec.decodeAndValidate(jsonStr);
        expect(decoded.schemaVersion, equals(8));
        expect(
          decoded.profile!.allergies,
          equals({'nuts', 'dairy', 'shellfish'}),
        );
        expect(decoded.dailyBiometrics.length, equals(2));
        expect(decoded.dailyBiometrics[0].steps, equals(9420));
        expect(
          decoded.dailyBiometrics[1].stepSource,
          'com.sec.android.app.shealth',
        );

        final decCheckIn = decoded.coachingCheckIns.single;
        expect(decCheckIn.signalSummaryJson, checkInV8.signalSummaryJson);
        expect(
          decCheckIn.appliedModificationsJson,
          checkInV8.appliedModificationsJson,
        );
        expect(decCheckIn.previousProgramJson, checkInV8.previousProgramJson);
        expect(decCheckIn.previousProfileJson, checkInV8.previousProfileJson);
        expect(
          decCheckIn.previousChallengesJson,
          checkInV8.previousChallengesJson,
        );

        final decGap = decoded.weeklyChallenges.firstWhere(
          (c) => c.id == 'ch_v8_gap',
        );
        expect(decGap.templateId, equals('ng_iron'));
        expect(decGap.ruleKind, equals('food_gap'));
        expect(
          decGap.rulePayload,
          equals('{"nutrientId":1,"k":1,"minGrams":100}'),
        );
        expect(decGap.hintFoodIds, equals([5251, 8158]));
        expect(decGap.isWildcard, isFalse);

        final decWc = decoded.weeklyChallenges.firstWhere(
          (c) => c.id == 'ch_v8_wc',
        );
        expect(decWc.templateId, equals('wc_spike_800'));
        expect(decWc.ruleKind, equals('wildcard'));
        expect(decWc.isWildcard, isTrue);

        expect(decoded.customFoods.single.dietTags, isNull);
        expect(decoded.customFoods.single.allergenTags, isNull);
        expect(decoded.customFoods.single.tagsVerified, equals(0));
        expect(decoded.customFoods.single.isSingleIngredient, equals(0));

        // End-to-end DB export & restore round-trip via DataExportScreen helpers
        final sourceDb = AppDatabase.inMemory();
        addTearDown(sourceDb.close);
        sourceDb.setUserId('athlete_001');
        sourceDb.profileDao.saveUserProfile(profileV8);
        sourceDb.insertCoachingCheckIn(checkInV8);
        sourceDb.challengesDao.upsertChallenge(foodGapChallenge);
        sourceDb.challengesDao.upsertChallenge(wildcardChallenge);
        sourceDb.biometricsDao.upsertDailySteps(
          '2026-12-05',
          9420,
          stepSource: 'health_connect',
        );
        sourceDb.biometricsDao.upsertDailySteps(
          '2026-12-06',
          10850,
          stepSource: 'com.sec.android.app.shealth',
        );
        sourceDb.foodDao.insertFood(customFood);

        final exportedJson = DataExportScreen.exportFullBackupJson(
          sourceDb,
          profileV8,
        );
        final reDecoded = BackupCodec.decodeAndValidate(exportedJson);

        final targetDb = AppDatabase.inMemory();
        addTearDown(targetDb.close);
        targetDb.setUserId('athlete_001');
        DataExportScreen.restoreBackupIntoDatabase(targetDb, reDecoded);

        final restoredProfile = targetDb.profileDao.getUserProfile()!;
        expect(
          restoredProfile.allergies,
          equals({'nuts', 'dairy', 'shellfish'}),
        );

        final restoredSteps = targetDb.biometricsDao.getStepsRange(
          '2026-12-01',
          '2026-12-31',
        );
        expect(restoredSteps.length, equals(2));
        expect(restoredSteps[0].steps, equals(9420));
        expect(restoredSteps[1].stepSource, 'com.sec.android.app.shealth');

        final restoredCheckIns = targetDb.getCoachingCheckIns();
        expect(
          restoredCheckIns.single.previousProgramJson,
          checkInV8.previousProgramJson,
        );
        expect(
          restoredCheckIns.single.previousProfileJson,
          checkInV8.previousProfileJson,
        );
        expect(
          restoredCheckIns.single.previousChallengesJson,
          checkInV8.previousChallengesJson,
        );

        final restoredChallenges = targetDb.challengesDao.getActiveChallenges();
        final restoredGap = restoredChallenges.firstWhere(
          (c) => c.id == 'ch_v8_gap',
        );
        expect(restoredGap.templateId, equals('ng_iron'));
        expect(restoredGap.ruleKind, equals('food_gap'));
        expect(restoredGap.hintFoodIds, equals([5251, 8158]));
        expect(restoredGap.isWildcard, isFalse);

        final restoredCustomFoods = targetDb.foodDao.getCustomFoods();
        expect(restoredCustomFoods.single.name, equals('Custom Protein Oats'));
        expect(restoredCustomFoods.single.dietTags, isNull);
        expect(restoredCustomFoods.single.tagsVerified, equals(0));
      },
    );

    test(
      'UserProfile.allergies equality/JSON and CoachingCheckIn deleteCoachingCheckIn work cleanly',
      () {
        final p1 = sampleProfile.copyWith(allergies: {'soy', 'gluten'});
        final p2 = UserProfile.fromJson(p1.toJson());
        expect(p2, equals(p1));
        expect(p2.hashCode, equals(p1.hashCode));
        expect(p2.allergies, equals({'soy', 'gluten'}));

        final p3 = p1.copyWith(allergies: {'nuts'});
        expect(p3, isNot(equals(p1)));

        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        db.setUserId('tenant_a');
        final chkA = CoachingCheckIn(
          id: 'chk_del_1',
          checkInDate: DateTime(2026, 12, 1),
          previousCalories: 2000,
          recommendedCalories: 1950,
          expenditureKcal: 2400,
          weightTrendKg: 75,
          isAccepted: true,
          statusNote: 'ok',
          createdAt: DateTime(2026, 12, 1, 8),
          previousProgramJson: '{"p":1}',
        );
        db.insertCoachingCheckIn(chkA, userId: 'tenant_a');
        db.insertCoachingCheckIn(
          CoachingCheckIn(
            id: 'chk_del_2',
            checkInDate: DateTime(2026, 12, 1),
            previousCalories: 2100,
            recommendedCalories: 2050,
            expenditureKcal: 2500,
            weightTrendKg: 80,
            isAccepted: true,
            statusNote: 'ok',
            createdAt: DateTime(2026, 12, 1, 8),
          ),
          userId: 'tenant_b',
        );

        db.deleteCoachingCheckIn('chk_del_1', userId: 'tenant_b');
        expect(db.getCoachingCheckIns(userId: 'tenant_a').length, equals(1));

        db.deleteCoachingCheckIn('chk_del_1', userId: 'tenant_a');
        expect(db.getCoachingCheckIns(userId: 'tenant_a'), isEmpty);
        expect(db.getCoachingCheckIns(userId: 'tenant_b').length, equals(1));
      },
    );
  });
}
