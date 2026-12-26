import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test(
    'DEEP-11: keto reconciliation respects <= 35g carb cap on high calories',
    () {
      final target = MacroAllocationService.computeDayMacros(
        calories: 3400,
        weightKg: 80,
        style: MacroProgramStyle.keto,
        proteinPref: ProteinPreference.moderate,
      );

      expect(target.carbsGrams, lessThanOrEqualTo(35.0));
      expect(
        (target.proteinGrams * 4 +
                target.fatGrams * 9 +
                target.carbsGrams * 4 -
                3400)
            .abs(),
        lessThanOrEqualTo(9.0),
      );
    },
  );

  test(
    'DEEP-11: calculateDailyAverageCalories guards NaN expenditure and huge floor',
    () {
      const profile = UserProfile(
        id: 'u1',
        name: 'Test',
        age: 28,
        heightCm: 175,
        currentWeightKg: 75,
        targetWeightKg: 75,
        isMale: true,
        goalType: GoalType.maintenance,
        weeklyRateOfChangePct: 0.0,
        programMode: ProgramMode.coached,
        proteinPreference: ProteinPreference.moderate,
        baselineExpenditureKcal: 2200.0,
        reverseDietPacing: 'moderate',
        calorieFloor: 9000.0,
      );

      final avg = MacroAllocationService.calculateDailyAverageCalories(
        expenditureKcal: double.nan,
        profile: profile,
        previousAvgCalories: 2000.0,
      );
      expect(avg.isFinite, isTrue);
      expect(avg, inInclusiveRange(800.0, 6500.0));
    },
  );

  test(
    'DEEP-04: Schema v9 upgrades v8 foods table with created_by_user_id',
    () {
      final rawDb = sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE foods (
          id INTEGER PRIMARY KEY, uuid TEXT NOT NULL, name TEXT NOT NULL,
          category TEXT NOT NULL, region TEXT NOT NULL, calories REAL NOT NULL,
          protein REAL NOT NULL, carbs REAL NOT NULL, fat REAL NOT NULL,
          fiber REAL NOT NULL, icon_svg TEXT NOT NULL, source TEXT NOT NULL,
          aliases TEXT, is_verified INTEGER NOT NULL DEFAULT 1,
          diet_tags TEXT, allergen_tags TEXT, tags_verified INTEGER NOT NULL DEFAULT 0,
          is_single_ingredient INTEGER NOT NULL DEFAULT 0
        );
      ''');
      rawDb.execute('PRAGMA user_version = 8;');

      DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

      expect(
        rawDb.select('PRAGMA user_version;').first.values.first,
        equals(10),
      );
      final cols = rawDb
          .select("PRAGMA table_info('foods');")
          .map((r) => r['name'] as String)
          .toSet();
      expect(cols.contains('created_by_user_id'), isTrue);

      rawDb.close();
    },
  );

  test(
    'DEEP-04: custom foods are UUID-keyed, tenant-scoped, and cleared per user',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      const aliceFood = FoodItem(
        id: -1,
        uuid: 'custom_alice_oat',
        name: 'Alice Oat Mix',
        category: 'Custom',
        region: 'Custom',
        caloriesPer100g: 380,
        proteinPer100g: 14,
        carbsPer100g: 62,
        fatPer100g: 7,
        fiberPer100g: 10,
        iconSvg: 'i1.svg',
        source: 'Custom',
        aliases: '',
        isVerified: false,
      );
      const bobFood = FoodItem(
        id: -2,
        uuid: 'custom_bob_shake',
        name: 'Bob Protein Shake',
        category: 'Custom',
        region: 'Custom',
        caloriesPer100g: 120,
        proteinPer100g: 24,
        carbsPer100g: 3,
        fatPer100g: 1,
        fiberPer100g: 0,
        iconSvg: 'i1.svg',
        source: 'Custom',
        aliases: '',
        isVerified: false,
      );

      expect(
        FirestoreUserRepository.customFoodDocId(aliceFood),
        equals('custom_alice_oat'),
      );

      db.foodDao.insertFood(aliceFood, userId: 'uid_alice');
      db.foodDao.insertFood(bobFood, userId: 'uid_bob');
      db.foodDao.insertPortionUnit(
        const PortionUnit(
          id: 0,
          foodId: -1,
          unitName: 'scoop',
          gramWeight: 40,
          isDefault: true,
        ),
      );

      expect(
        db.foodDao.getCustomFoods(userId: 'uid_alice').map((f) => f.uuid),
        equals(['custom_alice_oat']),
      );
      expect(
        db.foodDao.getCustomFoods(userId: 'uid_bob').map((f) => f.uuid),
        equals(['custom_bob_shake']),
      );

      // Simulate cloud collision where remote food also carries id = -1 with a different UUID.
      FirestoreUserRepository.applyCloudSnapshotToDatabase(
        db,
        const CloudUserSnapshot(
          customFoods: [
            {
              'id': -1,
              'uuid': 'custom_remote_bar',
              'name': 'Remote Bar',
              'category': 'Custom',
              'region': 'Custom',
              'caloriesPer100g': 400,
              'proteinPer100g': 20,
              'carbsPer100g': 40,
              'fatPer100g': 15,
              'fiberPer100g': 5,
            },
          ],
        ),
        userId: 'uid_alice',
      );

      final aliceFoods = db.foodDao.getCustomFoods(userId: 'uid_alice');
      expect(
        aliceFoods.map((f) => f.uuid).toSet(),
        equals({'custom_alice_oat', 'custom_remote_bar'}),
      );

      // Clearing Alice must delete Alice's custom foods + portions without touching Bob.
      db.profileDao.clearUserData('uid_alice');
      expect(db.foodDao.getCustomFoods(userId: 'uid_alice'), isEmpty);
      expect(db.foodDao.getPortionUnitsForFood(-1), isEmpty);
      expect(
        db.foodDao.getCustomFoods(userId: 'uid_bob').map((f) => f.uuid),
        equals(['custom_bob_shake']),
      );
    },
  );

  test(
    'DEEP-03: water_logs serialize in daily bucket and hydrate without dropping',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final bucket = FirestoreUserRepository.buildDailyBucketMap(
        dateStr: '2026-12-20',
        foodLogs: const [],
        waterLogs: [
          WaterLog(
            date: '2026-12-20',
            amountMl: 500,
            loggedAt: DateTime(2026, 12, 20, 9, 0),
          ),
          WaterLog(
            date: '2026-12-20',
            amountMl: 750,
            loggedAt: DateTime(2026, 12, 20, 14, 0),
          ),
        ],
        dayComplete: null,
        dayNote: null,
        steps: null,
        stepSource: null,
        fastingSessions: const [],
        workouts: const [],
      );

      expect((bucket['waterLogs'] as List).length, equals(2));

      FirestoreUserRepository.applyCloudSnapshotToDatabase(
        db,
        CloudUserSnapshot(dailyLogs: [bucket]),
        userId: 'uid_alice',
      );

      expect(
        db.waterDao.getDailyWaterMl(
          DateTime(2026, 12, 20),
          userId: 'uid_alice',
        ),
        equals(1250),
      );
    },
  );

  test(
    'FoodDao.searchFoods and searchFoodsFiltered isolate custom foods by tenant',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      db.rawDb.execute('''
        INSERT INTO foods (
          id, uuid, name, category, region, calories, protein, carbs, fat, fiber,
          icon_svg, source, aliases, is_verified, created_by_user_id
        ) VALUES (
          100, 'cat_rice', 'Steamed Rice', 'Grains', 'Global', 130, 2.7, 28, 0.3, 0.4,
          'i1.svg', 'ICMR_NIN_USDA', 'chawal', 1, NULL
        );
      ''');
      db.foodDao.insertFood(
        const FoodItem(
          id: -1,
          uuid: 'custom_alice_shake',
          name: 'Alice Secret Shake',
          category: 'Custom',
          region: 'Custom',
          caloriesPer100g: 150,
          proteinPer100g: 25,
          carbsPer100g: 5,
          fatPer100g: 3,
          fiberPer100g: 1,
          iconSvg: 'i1.svg',
          source: 'Custom',
          aliases: 'shake',
          isVerified: false,
        ),
        userId: 'uid_alice',
      );
      db.rawDb.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');");

      final aliceResults = db.foodDao
          .searchFoods('shake', userId: 'uid_alice')
          .map((f) => f.uuid);
      final bobResults = db.foodDao
          .searchFoods('shake', userId: 'uid_bob')
          .map((f) => f.uuid);
      final bobFiltered = db.foodDao
          .searchFoodsFiltered('shake', userId: 'uid_bob')
          .map((f) => f.uuid);
      final bobEmpty = db.foodDao
          .searchFoods('', userId: 'uid_bob')
          .map((f) => f.uuid);

      expect(aliceResults, contains('custom_alice_shake'));
      expect(bobResults, isNot(contains('custom_alice_shake')));
      expect(bobFiltered, isNot(contains('custom_alice_shake')));
      expect(bobEmpty, contains('cat_rice'));
      expect(bobEmpty, isNot(contains('custom_alice_shake')));
    },
  );

  test(
    'DEEP-01: _hydrateDailyLogs merges offline foodLogs and waterLogs instead of wiping',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final localTime = DateTime(2026, 12, 20, 8, 30);
      final remoteTime = DateTime(2026, 12, 20, 13, 0);

      db.foodDao.insertFoodLog(
        FoodLogEntry(
          date: '2026-12-20',
          mealType: MealType.breakfast,
          foodId: 100,
          foodName: 'Offline Oats',
          servingQuantity: 1,
          unitName: 'bowl',
          gramWeight: 100,
          calories: 350,
          protein: 12,
          carbs: 60,
          fat: 6,
          fiber: 8,
          oilModifier: OilModifier.standard,
          loggedAt: localTime,
          iconSvg: 'i1.svg',
        ),
        userId: 'uid_alice',
      );
      db.waterDao.logWater(
        300,
        date: DateTime(2026, 12, 20),
        loggedAt: localTime,
        userId: 'uid_alice',
      );

      final remoteBucket = FirestoreUserRepository.buildDailyBucketMap(
        dateStr: '2026-12-20',
        foodLogs: [
          FoodLogEntry(
            date: '2026-12-20',
            mealType: MealType.lunch,
            foodId: 200,
            foodName: 'Remote Dal',
            servingQuantity: 1,
            unitName: 'bowl',
            gramWeight: 150,
            calories: 220,
            protein: 12,
            carbs: 32,
            fat: 5,
            fiber: 7,
            oilModifier: OilModifier.standard,
            loggedAt: remoteTime,
            iconSvg: 'i1.svg',
          ),
        ],
        waterLogs: [
          WaterLog(date: '2026-12-20', amountMl: 500, loggedAt: remoteTime),
        ],
        dayComplete: null,
        dayNote: null,
        steps: null,
        stepSource: null,
        fastingSessions: const [],
        workouts: const [],
      );

      FirestoreUserRepository.applyCloudSnapshotToDatabase(
        db,
        CloudUserSnapshot(dailyLogs: [remoteBucket]),
        userId: 'uid_alice',
      );

      final mergedFoods = db.foodDao.getFoodLogsForDate(
        '2026-12-20',
        userId: 'uid_alice',
      );
      expect(
        mergedFoods.map((f) => f.foodName).toSet(),
        equals({'Offline Oats', 'Remote Dal'}),
      );
      expect(
        db.waterDao.getDailyWaterMl(
          DateTime(2026, 12, 20),
          userId: 'uid_alice',
        ),
        equals(800),
      );
    },
  );
}
