import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/providers/app_providers.dart';

import '../mocks/mock_auth_service.dart';

class _RecordingCloudRepository implements UserCloudRepository {
  int pushRootCount = 0;
  int pushDailyBucketCount = 0;
  int pushWeightCount = 0;
  int deleteWeightCount = 0;
  int pushChallengeCount = 0;
  int hydrateCount = 0;
  int pushAllCount = 0;
  int deleteAllCount = 0;
  int clearPersistenceCount = 0;
  String? lastHydratedUid;
  String? lastDeletedUid;
  String? lastDailyDate;

  @override
  Future<void> pushRootState({
    required String uid,
    required UserProfile? profile,
    required Map<String, String> settings,
    required WeeklyMacroProgram? activeProgram,
    required bool onboardingCompleted,
  }) async {
    pushRootCount++;
  }

  @override
  Future<void> pushDailyBucket({
    required String uid,
    required String dateStr,
    required List<FoodLogEntry> foodLogs,
    List<WaterLog> waterLogs = const [],
    required bool? dayComplete,
    required String? dayNote,
    required int? steps,
    required String? stepSource,
    required List<FastingSession> fastingSessions,
    required List<WorkoutSession> workouts,
  }) async {
    pushDailyBucketCount++;
    lastDailyDate = dateStr;
  }

  @override
  Future<void> pushWeightLog({
    required String uid,
    required ScaleWeightEntry entry,
  }) async {
    pushWeightCount++;
  }

  @override
  Future<void> deleteWeightLog({
    required String uid,
    required String dateStr,
  }) async {
    deleteWeightCount++;
  }

  @override
  Future<void> pushBodyMeasurement({
    required String uid,
    required BodyMeasurementEntry entry,
  }) async {}

  @override
  Future<void> deleteBodyMeasurement({
    required String uid,
    required String id,
  }) async {}

  @override
  Future<void> pushCheckIn({
    required String uid,
    required CoachingCheckIn checkIn,
  }) async {}

  @override
  Future<void> deleteCheckIn({required String uid, required String id}) async {}

  @override
  Future<void> pushWeeklyChallenge({
    required String uid,
    required WeeklyChallengeModel challenge,
  }) async {
    pushChallengeCount++;
  }

  @override
  Future<void> deleteWeeklyChallenge({
    required String uid,
    required String id,
  }) async {}

  @override
  Future<void> pushCustomRecipe({
    required String uid,
    required CustomRecipe recipe,
  }) async {}

  @override
  Future<void> deleteCustomRecipe({
    required String uid,
    required String id,
  }) async {}

  @override
  Future<void> pushCustomFood({
    required String uid,
    required FoodItem food,
  }) async {}

  @override
  Future<void> deleteCustomFood({
    required String uid,
    required String docId,
  }) async {}

  @override
  Future<void> pushRepeatItem({
    required String uid,
    required RepeatItemRecord item,
  }) async {}

  @override
  Future<void> deleteRepeatItem({
    required String uid,
    required String id,
  }) async {}

  @override
  Future<void> pushMicroGoal({
    required String uid,
    required int nutrientId,
    required double target,
  }) async {}

  @override
  Future<void> deleteMicroGoal({
    required String uid,
    required int nutrientId,
  }) async {}

  @override
  Future<void> hydrateLocalCache({
    required String uid,
    required AppDatabase db,
  }) async {
    hydrateCount++;
    lastHydratedUid = uid;
  }

  @override
  Future<void> pushAllFromLocalCache({
    required String uid,
    required AppDatabase db,
  }) async {
    pushAllCount++;
  }

  @override
  Future<void> deleteAllUserData({required String uid}) async {
    deleteAllCount++;
    lastDeletedUid = uid;
  }

  @override
  Future<void> clearLocalPersistence() async {
    clearPersistenceCount++;
  }
}

void main() {
  group('FirestoreUserRepository serialization & hydration', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      db.close();
    });

    test('buildRootDocumentMap filters disallowed setting keys', () {
      const profile = UserProfile(
        id: 'usr_1',
        name: 'Test Athlete',
        currentWeightKg: 75,
        targetWeightKg: 70,
        heightCm: 175,
        age: 28,
        isMale: true,
        goalType: GoalType.fatLoss,
        programMode: ProgramMode.coached,
        weeklyRateOfChangePct: -0.5,
        proteinPreference: ProteinPreference.high,
        calorieFloor: 1400,
        baselineExpenditureKcal: 2300,
      );

      final doc = FirestoreUserRepository.buildRootDocumentMap(
        profile: profile,
        settings: {
          'unit_system': 'imperial',
          'gemini_api_key': 'secret-key',
          'bundled_catalog_version': '999',
          'onboarding_completed': 'true',
        },
        activeProgram: null,
        onboardingCompleted: true,
      );

      final settings = doc['settings'] as Map<String, String>;
      expect(settings['unit_system'], equals('imperial'));
      expect(settings['onboarding_completed'], equals('true'));
      expect(settings.containsKey('gemini_api_key'), isFalse);
      expect(settings.containsKey('bundled_catalog_version'), isFalse);
      expect(doc['onboardingCompleted'], isTrue);
    });

    test('buildDailyBucketMap serializes all daily fields', () {
      final now = DateTime(2026, 12, 12, 8, 30);
      final bucket = FirestoreUserRepository.buildDailyBucketMap(
        dateStr: '2026-12-12',
        foodLogs: [
          FoodLogEntry(
            id: 1,
            date: '2026-12-12',
            mealType: MealType.breakfast,
            foodId: 10,
            foodName: 'Oats',
            servingQuantity: 1,
            unitName: 'bowl',
            gramWeight: 80,
            calories: 300,
            protein: 10,
            carbs: 54,
            fat: 5,
            fiber: 8,
            oilModifier: OilModifier.standard,
            loggedAt: now,
          ),
        ],
        dayComplete: true,
        dayNote: 'Strong session',
        steps: 9500,
        stepSource: 'health_connect',
        fastingSessions: const [],
        workouts: const [],
      );

      expect(bucket['date'], equals('2026-12-12'));
      expect((bucket['foodLogs'] as List).length, equals(1));
      expect(bucket['dayComplete'], isTrue);
      expect(bucket['dayNote'], equals('Strong session'));
      expect(bucket['steps'], equals(9500));
      expect(bucket['stepSource'], equals('health_connect'));
    });

    test(
      'applyCloudSnapshotToDatabase hydrates data, enforces negative custom_foods IDs, and filters settings',
      () {
        const profile = UserProfile(
          id: 'usr_cloud',
          name: 'Cloud Athlete',
          currentWeightKg: 80,
          targetWeightKg: 74,
          heightCm: 180,
          age: 30,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.5,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1500,
          baselineExpenditureKcal: 2500,
        );

        final snapshot = CloudUserSnapshot(
          rootData: {
            'profile': BackupCodec.profileToMap(profile),
            'settings': {
              'unit_system': 'imperial',
              'gemini_api_key': 'malicious_secret',
              'bundled_catalog_version': '9999',
            },
            'onboardingCompleted': true,
          },
          customFoods: [
            {
              'id': 42, // Positive ID must be remapped to < 0!
              'uuid': '42',
              'name': 'Homemade Granola',
              'category': 'Custom',
              'region': 'Home',
              'caloriesPer100g': 450.0,
              'proteinPer100g': 12.0,
              'carbsPer100g': 60.0,
              'fatPer100g': 18.0,
              'fiberPer100g': 7.0,
            },
          ],
          dailyLogs: [
            {
              'date': '2026-12-12',
              'foodLogs': [
                {
                  'id': 1,
                  'date': '2026-12-12',
                  'mealType': 'breakfast',
                  'foodId': 42,
                  'foodName': 'Homemade Granola',
                  'servingQuantity': 1.0,
                  'unitName': 'serving',
                  'gramWeight': 100.0,
                  'calories': 450.0,
                  'protein': 12.0,
                  'carbs': 60.0,
                  'fat': 18.0,
                  'fiber': 7.0,
                  'oilModifier': 'Standard',
                  'loggedAt': '2026-12-12T08:00:00.000',
                },
              ],
              'dayComplete': true,
              'dayNote': 'Hydrated note',
              'steps': 10200,
              'stepSource': 'health_connect',
            },
          ],
          weightLogs: [
            {
              'date': '2026-12-12',
              'weightKg': 79.4,
              'note': 'Morning',
              'source': 'manual',
            },
          ],
          microGoals: [
            {'nutrientId': 1003, 'target': 150.0},
          ],
        );

        FirestoreUserRepository.applyCloudSnapshotToDatabase(db, snapshot);

        expect(db.getUserProfile()?.name, equals('Cloud Athlete'));
        expect(db.getSetting('unit_system', ''), equals('imperial'));
        expect(db.getSetting('onboarding_completed', ''), equals('true'));
        expect(db.getSetting('gemini_api_key', ''), isEmpty);
        expect(db.getSetting('bundled_catalog_version', ''), isEmpty);

        final customFoods = db.foodDao.getCustomFoods();
        expect(customFoods.length, equals(1));
        expect(customFoods.first.id, lessThan(0));
        expect(customFoods.first.uuid.startsWith('custom_'), isTrue);

        final foodLogs = db.getFoodLogsForDate('2026-12-12');
        expect(foodLogs.length, equals(1));
        expect(foodLogs.first.foodId, equals(customFoods.first.id));
        expect(db.isDayComplete('2026-12-12'), isTrue);
        expect(
          db.diaryToolsDao.getAllDayNotes()['2026-12-12'],
          equals('Hydrated note'),
        );
        expect(db.getAllWeightLogs().first.weightKg, closeTo(79.4, 0.01));
        expect(db.diaryToolsDao.getCustomMicroGoals()[1003], equals(150.0));
      },
    );

    test('NoopUserCloudRepository executes safely without Firebase', () async {
      const noop = NoopUserCloudRepository();
      await noop.hydrateLocalCache(uid: 'u1', db: db);
      await noop.pushAllFromLocalCache(uid: 'u1', db: db);
      await noop.deleteAllUserData(uid: 'u1');
      await noop.clearLocalPersistence();
    });
  });

  group('Write-through hooks & Auth lifecycle', () {
    late AppDatabase db;
    late MockAuthService mockAuth;
    late _RecordingCloudRepository cloudRepo;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.inMemory();
      final user = UserAccount.fromGoogle(
        googleUserId: 'uid_cloud_1',
        displayName: 'Cloud User',
        email: 'cloud@sique.app',
      );
      mockAuth = MockAuthService(initialUser: user);
      cloudRepo = _RecordingCloudRepository();
      db.saveAccountSession(user);

      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(mockAuth),
          userCloudRepositoryProvider.overrideWithValue(cloudRepo),
        ],
      );
    });

    tearDown(() {
      container.dispose();
      db.close();
    });

    test(
      'write-through hooks push profile, food, weight, and challenge mutations',
      () async {
        final profile = container.read(userProfileProvider);
        container
            .read(userProfileProvider.notifier)
            .updateProfile(
              profile.copyWith(name: 'Updated Name'),
              regenerateProgram: false,
            );

        container.read(selectedDateProvider.notifier).set('2026-12-12');
        container
            .read(dailyFoodLogsProvider.notifier)
            .addFood(
              FoodLogEntry(
                id: 0,
                date: '2026-12-12',
                mealType: MealType.lunch,
                foodId: 1,
                foodName: 'Chicken',
                servingQuantity: 1,
                unitName: 'g',
                gramWeight: 100,
                calories: 165,
                protein: 31,
                carbs: 0,
                fat: 3.6,
                fiber: 0,
                oilModifier: OilModifier.standard,
                loggedAt: DateTime(2026, 12, 12, 12, 0),
              ),
            );

        container
            .read(weightLogsProvider.notifier)
            .logWeight('2026-12-12', 74.2, 'AM');
        container.read(weightLogsProvider.notifier).deleteWeight('2026-12-12');

        final challenges = container.read(weeklyChallengesProvider);
        if (challenges.isNotEmpty) {
          container
              .read(weeklyChallengesProvider.notifier)
              .incrementProgress(challenges.first.id, 1.0);
        }

        // Allow 350ms debounced root/daily writes to fire.
        await Future<void>.delayed(const Duration(milliseconds: 450));

        expect(cloudRepo.pushRootCount, greaterThanOrEqualTo(1));
        expect(cloudRepo.pushDailyBucketCount, greaterThanOrEqualTo(1));
        expect(cloudRepo.lastDailyDate, equals('2026-12-12'));
        expect(cloudRepo.pushWeightCount, equals(1));
        expect(cloudRepo.deleteWeightCount, equals(1));
        if (challenges.isNotEmpty) {
          expect(cloudRepo.pushChallengeCount, greaterThanOrEqualTo(1));
        }
      },
    );

    test('signInWithGoogle hydrates local cache from cloud', () async {
      final notifier = container.read(authNotifierProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      final before = cloudRepo.hydrateCount;
      await notifier.signInWithGoogle();
      expect(cloudRepo.hydrateCount, equals(before + 1));
      expect(cloudRepo.lastHydratedUid, isNotNull);
    });

    test(
      'signOut wipes local cache and preserves Firestore cloud data',
      () async {
        await container.read(authNotifierProvider.notifier).signOut();

        expect(cloudRepo.clearPersistenceCount, equals(1));
        expect(cloudRepo.deleteAllCount, equals(0));
        expect(db.getAccountSession(), isNull);
        expect(
          container.read(authNotifierProvider),
          isA<AuthUnauthenticated>(),
        );
      },
    );

    test(
      'deleteAccount deletes all Firestore user data and clears persistence',
      () async {
        final authState = container.read(authNotifierProvider);
        final expectedUid = authState.user.id;

        final ok = await container
            .read(authNotifierProvider.notifier)
            .deleteAccount();
        expect(ok, isTrue);
        expect(cloudRepo.deleteAllCount, equals(1));
        expect(cloudRepo.lastDeletedUid, equals(expectedUid));
        expect(cloudRepo.clearPersistenceCount, equals(1));
        expect(db.getAccountSession(), isNull);
      },
    );

    test(
      'applyCloudSnapshotToDatabase re-hydrates existing dates without nested transaction or ID collisions',
      () {
        // Seed local food logs on two dates with overlapping local IDs.
        db.insertFoodLog(
          FoodLogEntry(
            id: 1,
            date: '2026-12-10',
            mealType: MealType.lunch,
            foodId: 10,
            foodName: 'Local Lunch',
            servingQuantity: 1,
            unitName: 'bowl',
            gramWeight: 200,
            calories: 400,
            protein: 20,
            carbs: 50,
            fat: 10,
            fiber: 5,
            oilModifier: OilModifier.none,
            loggedAt: DateTime(2026, 12, 10, 13),
          ),
        );
        db.insertFoodLog(
          FoodLogEntry(
            id: 2,
            date: '2026-12-11',
            mealType: MealType.dinner,
            foodId: 11,
            foodName: 'Local Dinner',
            servingQuantity: 1,
            unitName: 'plate',
            gramWeight: 250,
            calories: 500,
            protein: 25,
            carbs: 55,
            fat: 15,
            fiber: 6,
            oilModifier: OilModifier.none,
            loggedAt: DateTime(2026, 12, 11, 20),
          ),
        );

        final cloudFoodA = FoodLogEntry(
          id: 1,
          date: '2026-12-10',
          mealType: MealType.breakfast,
          foodId: 10,
          foodName: 'Cloud Oats',
          servingQuantity: 1,
          unitName: 'bowl',
          gramWeight: 80,
          calories: 300,
          protein: 10,
          carbs: 54,
          fat: 5,
          fiber: 8,
          oilModifier: OilModifier.none,
          loggedAt: DateTime(2026, 12, 10, 8),
        );
        final cloudFoodB = FoodLogEntry(
          id: 1,
          date: '2026-12-11',
          mealType: MealType.lunch,
          foodId: 11,
          foodName: 'Cloud Paneer',
          servingQuantity: 1,
          unitName: 'bowl',
          gramWeight: 150,
          calories: 380,
          protein: 24,
          carbs: 12,
          fat: 26,
          fiber: 2,
          oilModifier: OilModifier.none,
          loggedAt: DateTime(2026, 12, 11, 13),
        );

        final snapshot = CloudUserSnapshot(
          dailyLogs: [
            FirestoreUserRepository.buildDailyBucketMap(
              dateStr: '2026-12-10',
              foodLogs: [cloudFoodA],
              dayComplete: true,
              dayNote: 'Cloud note 10',
              steps: 8000,
              stepSource: 'health_connect',
              fastingSessions: const [],
              workouts: const [],
            ),
            FirestoreUserRepository.buildDailyBucketMap(
              dateStr: '2026-12-11',
              foodLogs: [cloudFoodB],
              dayComplete: false,
              dayNote: '',
              steps: 7000,
              stepSource: 'health_connect',
              fastingSessions: const [],
              workouts: const [],
            ),
          ],
        );

        FirestoreUserHydrator.applyCloudSnapshotToDatabase(db, snapshot);

        final logs10 = db.getFoodLogsForDate('2026-12-10');
        final logs11 = db.getFoodLogsForDate('2026-12-11');
        // Merge semantics (DEEP-01): both local offline entries and remote cloud
        // entries survive hydration without duplicating on repeated sync.
        expect(logs10.length, equals(2));
        expect(
          logs10.map((e) => e.foodName).toSet(),
          equals({'Local Lunch', 'Cloud Oats'}),
        );
        expect(logs11.length, equals(2));
        expect(
          logs11.map((e) => e.foodName).toSet(),
          equals({'Local Dinner', 'Cloud Paneer'}),
        );

        // Re-hydrating the same snapshot must be strictly idempotent.
        FirestoreUserHydrator.applyCloudSnapshotToDatabase(db, snapshot);
        expect(db.getFoodLogsForDate('2026-12-10').length, equals(2));
        expect(db.getFoodLogsForDate('2026-12-11').length, equals(2));
      },
    );
  });
}
