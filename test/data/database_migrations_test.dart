import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  group('Database Migrations and Profile Column Schema Evolution', () {
    test(
      'Fresh database migration ladder upgrades user_version to current with WAL and foreign keys',
      () {
        final rawDb = sqlite3.openInMemory();
        DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

        // Verify user_version is 4
        final versionResult = rawDb.select('PRAGMA user_version;');
        expect(
          versionResult.first.values.first,
          equals(DatabaseMigrations.currentVersion),
        );

        // Verify foreign_keys enabled
        final fkResult = rawDb.select('PRAGMA foreign_keys;');
        expect(fkResult.first.values.first, equals(1));

        // Verify all new columns exist in user_profile
        final tableInfo = rawDb.select("PRAGMA table_info('user_profile');");
        final columnNames = tableInfo.map((r) => r['name'] as String).toSet();

        expect(columnNames.contains('diet_type'), isTrue);
        expect(columnNames.contains('calorie_floor_type'), isTrue);
        expect(columnNames.contains('lifting_experience'), isTrue);
        expect(columnNames.contains('cardio_experience'), isTrue);
        expect(columnNames.contains('body_fat_range'), isTrue);
        expect(columnNames.contains('weight_history_max'), isTrue);
        expect(columnNames.contains('distribution_mode'), isTrue);
        expect(columnNames.contains('date_of_birth'), isTrue);
        expect(columnNames.contains('user_id'), isTrue);

        rawDb.close();
      },
    );

    test(
      'Upgrading v1 database with existing profile preserves existing data and adds new columns',
      () {
        final rawDb = sqlite3.openInMemory();

        // Create v1 schema manually without new columns
        rawDb.execute('''
        CREATE TABLE user_profile (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          current_weight REAL NOT NULL,
          target_weight REAL NOT NULL,
          height_cm REAL NOT NULL,
          age INTEGER NOT NULL,
          is_male INTEGER NOT NULL,
          goal_type TEXT NOT NULL,
          program_mode TEXT NOT NULL,
          weekly_rate REAL NOT NULL,
          protein_preference TEXT NOT NULL,
          calorie_floor REAL NOT NULL,
          baseline_expenditure REAL NOT NULL,
          custom_calories REAL,
          custom_protein REAL,
          custom_carbs REAL,
          custom_fat REAL
        );
        PRAGMA user_version = 1;
      ''');

        // Insert pre-existing v1 profile record
        rawDb.execute('''
        INSERT INTO user_profile (
          id, name, current_weight, target_weight, height_cm, age, is_male,
          goal_type, program_mode, weekly_rate, protein_preference,
          calorie_floor, baseline_expenditure
        ) VALUES (
          'user_legacy', 'Legacy User', 80.0, 75.0, 180.0, 30, 1,
          'fatLoss', 'coached', -0.5, 'high', 1400.0, 2400.0
        );
      ''');

        // Run migration
        DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

        // Verify version upgraded to current
        final versionResult = rawDb.select('PRAGMA user_version;');
        expect(
          versionResult.first.values.first,
          equals(DatabaseMigrations.currentVersion),
        );

        final appDb = AppDatabase(rawDb, isInMemory: true);
        final profile = appDb.getUserProfile();

        expect(profile, isNotNull);
        expect(profile!.id, equals('user_legacy'));
        expect(profile.name, equals('Legacy User'));
        expect(profile.currentWeightKg, equals(80.0));
        // Verify new columns defaulted safely
        expect(profile.dietType, equals('standard'));
        expect(profile.calorieFloorType, equals('standard'));
        expect(profile.liftingExperience, equals('beginner'));
        expect(profile.cardioExperience, equals('beginner'));
        expect(profile.bodyFatRange, isNull);
        expect(profile.weightHistoryMax, isNull);
        expect(profile.distributionMode, equals('even'));

        appDb.close();
      },
    );

    test(
      'Saving and retrieving UserProfile preserves all new profile attributes',
      () {
        final appDb = AppDatabase.inMemory();

        const advancedProfile = UserProfile(
          id: 'user_advanced',
          name: 'Sique Athlete',
          currentWeightKg: 82.5,
          targetWeightKg: 78.0,
          heightCm: 182.0,
          age: 26,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.6,
          proteinPreference: ProteinPreference.extraHigh,
          calorieFloor: 1500.0,
          baselineExpenditureKcal: 2650.0,
          dietType: 'vegan',
          calorieFloorType: 'dynamic',
          liftingExperience: 'advanced',
          cardioExperience: 'intermediate',
          bodyFatRange: '12-15%',
          weightHistoryMax: 95.0,
          distributionMode: 'shiftedWorkout',
        );

        appDb.saveUserProfile(advancedProfile);

        final retrieved = appDb.getUserProfile();
        expect(retrieved, isNotNull);
        expect(retrieved!.dietType, equals('vegan'));
        expect(retrieved.calorieFloorType, equals('dynamic'));
        expect(retrieved.liftingExperience, equals('advanced'));
        expect(retrieved.cardioExperience, equals('intermediate'));
        expect(retrieved.bodyFatRange, equals('12-15%'));
        expect(retrieved.weightHistoryMax, equals(95.0));
        expect(retrieved.distributionMode, equals('shiftedWorkout'));

        appDb.close();
      },
    );

    test(
      'Foreign keys pragma actively enforces referential integrity constraints',
      () {
        final rawDb = sqlite3.openInMemory();
        DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

        // Verify PRAGMA foreign_keys is 1
        final fkPragma = rawDb.select('PRAGMA foreign_keys;');
        expect(fkPragma.first.values.first, equals(1));

        // Create test tables with foreign key relationship
        rawDb.execute('''
        CREATE TABLE fk_parent (
          id TEXT PRIMARY KEY,
          label TEXT NOT NULL
        );
        CREATE TABLE fk_child (
          id TEXT PRIMARY KEY,
          parent_id TEXT NOT NULL,
          FOREIGN KEY (parent_id) REFERENCES fk_parent(id) ON DELETE CASCADE
        );
      ''');

        rawDb.execute(
          "INSERT INTO fk_parent (id, label) VALUES ('p1', 'Parent 1');",
        );

        // Valid insert should succeed
        rawDb.execute(
          "INSERT INTO fk_child (id, parent_id) VALUES ('c1', 'p1');",
        );
        final childCount = rawDb
            .select('SELECT COUNT(*) as cnt FROM fk_child;')
            .first['cnt'];
        expect(childCount, equals(1));

        // Invalid insert referencing non-existent parent must throw SqliteException
        expect(
          () => rawDb.execute(
            "INSERT INTO fk_child (id, parent_id) VALUES ('c2', 'nonexistent');",
          ),
          throwsA(isA<SqliteException>()),
        );

        // CASCADE delete: deleting parent deletes child
        rawDb.execute("DELETE FROM fk_parent WHERE id = 'p1';");
        final remainingChildren = rawDb
            .select('SELECT COUNT(*) as cnt FROM fk_child;')
            .first['cnt'];
        expect(remainingChildren, equals(0));

        rawDb.close();
      },
    );

    test('DatabaseMigrations configures busy_timeout to 5000ms', () {
      final rawDb = sqlite3.openInMemory();
      DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

      final result = rawDb.select('PRAGMA busy_timeout;');
      expect(result.first.values.first, equals(5000));

      rawDb.close();
    });

    test(
      'File-based database configures journal_mode=WAL and synchronous=NORMAL',
      () {
        final tempDir = Directory.systemTemp.createTempSync('sique_test_wal_');
        final dbPath = p.join(tempDir.path, 'wal_test.db');
        final fileDb = sqlite3.open(dbPath);

        try {
          DatabaseMigrations.initializeAndMigrate(fileDb, isInMemory: false);

          final journalMode = fileDb.select('PRAGMA journal_mode;');
          expect(
            (journalMode.first.values.first as String).toLowerCase(),
            equals('wal'),
          );

          final synchronous = fileDb.select('PRAGMA synchronous;');
          // SQLite synchronous NORMAL corresponds to value 1
          expect(synchronous.first.values.first, equals(1));
        } finally {
          fileDb.close();
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        }
      },
    );

    test(
      'Failed migration rolls back changes and preserves prior user_version',
      () {
        final rawDb = sqlite3.openInMemory();
        DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

        // Current user_version is 5
        final initialVersion = rawDb
            .select('PRAGMA user_version;')
            .first
            .values
            .first;
        expect(initialVersion, equals(DatabaseMigrations.currentVersion));

        // Attempt a failing migration step to version 6
        expect(
          () => DatabaseMigrations.runStepForTest(rawDb, 6, (db) {
            db.execute('CREATE TABLE step6_rollback_table (id INT);');
            throw Exception('Simulated migration crash');
          }),
          throwsA(isA<Exception>()),
        );

        // Verify user_version remained 5
        final postFailureVersion = rawDb
            .select('PRAGMA user_version;')
            .first
            .values
            .first;
        expect(postFailureVersion, equals(DatabaseMigrations.currentVersion));

        // Verify step6_rollback_table was rolled back and does not exist
        final checkTable = rawDb.select(
          "SELECT count(*) as cnt FROM sqlite_master WHERE type='table' AND name='step6_rollback_table';",
        );
        expect(checkTable.first['cnt'], equals(0));

        rawDb.close();
      },
    );

    test('Isolated step-by-step v0 -> v1 -> v2 -> v3 migration ladder', () {
      final rawDb = sqlite3.openInMemory();

      // Starts at v0
      final v0 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v0, equals(0));

      // Verify user_profile table does not exist initially
      final initialTables = rawDb.select(
        "SELECT count(*) as cnt FROM sqlite_master WHERE type='table' AND name='user_profile';",
      );
      expect(initialTables.first['cnt'], equals(0));

      // Apply Step 1
      DatabaseMigrations.applyStepForTest(rawDb, 1);
      final v1 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v1, equals(1));

      // Verify user_profile table exists under v1
      final tableInfoV1 = rawDb.select("PRAGMA table_info('user_profile');");
      expect(tableInfoV1, isNotEmpty);

      // Apply Step 2
      DatabaseMigrations.applyStepForTest(rawDb, 2);
      final v2 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v2, equals(2));

      // Verify diet_type column exists in user_profile
      final tableInfoV2 = rawDb.select("PRAGMA table_info('user_profile');");
      final colsV2 = tableInfoV2.map((r) => r['name'] as String).toSet();
      expect(colsV2.contains('diet_type'), isTrue);

      // Apply Step 3
      DatabaseMigrations.applyStepForTest(rawDb, 3);
      final v3 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v3, equals(3));

      // Verify date_of_birth column exists in user_profile under v3
      final tableInfoV3 = rawDb.select("PRAGMA table_info('user_profile');");
      final colsV3 = tableInfoV3.map((r) => r['name'] as String).toSet();
      expect(colsV3.contains('date_of_birth'), isTrue);

      // Verify food_logs user_id column exists
      final foodLogCols = rawDb
          .select("PRAGMA table_info('food_logs');")
          .map((r) => r['name'] as String)
          .toSet();
      expect(foodLogCols.contains('user_id'), isTrue);

      // Apply Step 4
      DatabaseMigrations.applyStepForTest(rawDb, 4);
      final v4 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v4, equals(4));

      // Apply Step 5
      DatabaseMigrations.applyStepForTest(rawDb, 5);
      final v5 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v5, equals(5));

      // Verify new Wave 4 tables exist under v5
      final tablesV5 = rawDb
          .select("SELECT name FROM sqlite_master WHERE type='table';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(tablesV5.contains('body_measurements'), isTrue);
      expect(tablesV5.contains('weekly_challenges'), isTrue);
      expect(tablesV5.contains('challenge_daily_progress'), isTrue);
      expect(tablesV5.contains('water_logs'), isTrue);
      expect(tablesV5.contains('fasting_sessions'), isTrue);

      // Verify user_profile v5 extension columns exist
      final profileColsV5 = rawDb
          .select("PRAGMA table_info('user_profile');")
          .map((r) => r['name'] as String)
          .toSet();
      expect(profileColsV5.contains('reverse_diet_pacing'), isTrue);
      expect(profileColsV5.contains('is_in_diet_break'), isTrue);
      expect(profileColsV5.contains('daily_water_target_ml'), isTrue);
      expect(profileColsV5.contains('default_fasting_protocol'), isTrue);
      expect(profileColsV5.contains('peri_workout_timing_enabled'), isTrue);
      expect(profileColsV5.contains('neck_circumference_cm'), isTrue);

      // Verify coaching_check_ins v5 audit trail columns exist
      final checkInColsV5 = rawDb
          .select("PRAGMA table_info('coaching_check_ins');")
          .map((r) => r['name'] as String)
          .toSet();
      expect(checkInColsV5.contains('raw_calorie_delta'), isTrue);
      expect(checkInColsV5.contains('damped_calorie_delta'), isTrue);
      expect(checkInColsV5.contains('was_clamped'), isTrue);
      expect(checkInColsV5.contains('silent_recomp_detected'), isTrue);

      // Apply Step 6
      DatabaseMigrations.applyStepForTest(rawDb, 6);
      final v6 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v6, equals(6));

      final tablesV6 = rawDb
          .select("SELECT name FROM sqlite_master WHERE type='table';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(tablesV6.contains('custom_recipes'), isTrue);
      expect(tablesV6.contains('recipe_ingredients'), isTrue);
      expect(tablesV6.contains('barcode_cache'), isTrue);
      expect(tablesV6.contains('nutrient_definitions'), isTrue);
      expect(tablesV6.contains('food_nutrients'), isTrue);

      final nutrientCount =
          rawDb
                  .select('SELECT COUNT(*) AS cnt FROM nutrient_definitions;')
                  .first['cnt']
              as int;
      expect(nutrientCount, equals(10));

      // Apply Step 7
      DatabaseMigrations.applyStepForTest(rawDb, 7);
      final v7 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v7, equals(7));

      final tablesV7 = rawDb
          .select("SELECT name FROM sqlite_master WHERE type='table';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(tablesV7.contains('repeat_items'), isTrue);
      expect(tablesV7.contains('day_notes'), isTrue);
      expect(tablesV7.contains('micro_goals'), isTrue);

      final nutrientCountV7 =
          rawDb
                  .select('SELECT COUNT(*) AS cnt FROM nutrient_definitions;')
                  .first['cnt']
              as int;
      expect(nutrientCountV7, equals(36));

      // Apply Step 8
      DatabaseMigrations.applyStepForTest(rawDb, 8);
      final v8 = rawDb.select('PRAGMA user_version;').first.values.first;
      expect(v8, equals(8));

      final tablesV8 = rawDb
          .select("SELECT name FROM sqlite_master WHERE type='table';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(tablesV8.contains('daily_biometrics'), isTrue);

      rawDb.close();
    });

    test('Higher user_version is protected from downgrade overwrite', () {
      final rawDb = sqlite3.openInMemory();
      rawDb.execute('PRAGMA user_version = 10;');

      DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);

      final versionResult = rawDb.select('PRAGMA user_version;');
      expect(versionResult.first.values.first, equals(10));

      rawDb.close();
    });
  });

  group('Schema v8 Migration, Backfill & BiometricsDao', () {
    test(
      'Fresh v8 schema creates daily_biometrics without active_kcal and adds v8 columns',
      () {
        expect(DatabaseMigrations.currentVersion, equals(10));

        final appDb = AppDatabase.inMemory();
        final rawDb = appDb.rawDb;

        final bioCols = rawDb
            .select("PRAGMA table_info('daily_biometrics');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          bioCols,
          containsAll([
            'user_id',
            'date',
            'steps',
            'step_source',
            'updated_at',
          ]),
        );
        expect(bioCols.contains('active_kcal'), isFalse);

        final profileCols = rawDb
            .select("PRAGMA table_info('user_profile');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(profileCols.contains('allergies'), isTrue);

        final challengeCols = rawDb
            .select("PRAGMA table_info('weekly_challenges');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          challengeCols,
          containsAll([
            'template_id',
            'rule_kind',
            'rule_payload',
            'hint_food_ids',
            'is_wildcard',
          ]),
        );

        final checkInCols = rawDb
            .select("PRAGMA table_info('coaching_check_ins');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          checkInCols,
          containsAll([
            'signal_summary_json',
            'applied_modifications_json',
            'previous_program_json',
            'previous_profile_json',
            'previous_challenges_json',
          ]),
        );

        final foodCols = rawDb
            .select("PRAGMA table_info('foods');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          foodCols,
          containsAll([
            'diet_tags',
            'allergen_tags',
            'tags_verified',
            'is_single_ingredient',
          ]),
        );

        appDb.close();
      },
    );

    test(
      'Upgrading v7 database to v8 preserves existing rows and adds v8 columns with safe defaults',
      () {
        final rawDb = sqlite3.openInMemory();
        rawDb.execute('''
        CREATE TABLE foods (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL,
          category TEXT NOT NULL,
          region TEXT NOT NULL,
          calories REAL NOT NULL,
          protein REAL NOT NULL,
          carbs REAL NOT NULL,
          fat REAL NOT NULL,
          fiber REAL NOT NULL,
          icon_svg TEXT NOT NULL,
          source TEXT NOT NULL,
          aliases TEXT NOT NULL,
          is_verified INTEGER NOT NULL DEFAULT 1
        );
        CREATE TABLE portion_units (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          food_id INTEGER NOT NULL,
          unit_name TEXT NOT NULL,
          gram_weight REAL NOT NULL,
          is_default INTEGER NOT NULL DEFAULT 0
        );
      ''');

        for (var v = 1; v <= 7; v++) {
          DatabaseMigrations.applyStepForTest(rawDb, v);
        }
        expect(
          rawDb.select('PRAGMA user_version;').first.values.first,
          equals(7),
        );

        rawDb.execute('''
        INSERT INTO foods (
          id, uuid, name, category, region, calories, protein, carbs,
          fat, fiber, icon_svg, source, aliases, is_verified
        ) VALUES (
          1001, 'v7-food-uuid', 'V7 Dal', 'Dals & Lentils', 'Pan-Indian',
          120.0, 6.0, 18.0, 2.0, 4.0, 'i10.svg', 'ICMR-NIN IFCT 2017', 'dal', 1
        );
        INSERT INTO user_profile (
          id, user_id, name, current_weight, target_weight, height_cm, age, is_male,
          goal_type, program_mode, weekly_rate, protein_preference,
          calorie_floor, baseline_expenditure
        ) VALUES (
          'p1', 'default_user', 'V7 User', 75.0, 70.0, 175.0, 28, 1,
          'fatLoss', 'coached', -0.5, 'high', 1400.0, 2300.0
        );
        INSERT INTO weekly_challenges (
          id, user_id, type, title, description, target_metric, target_value,
          current_value, unit, status, week_start_date, week_end_date, created_at
        ) VALUES (
          'c1', 'default_user', 'proteinAnchor', 'Protein', 'Desc', 'protein', 5.0,
          2.0, 'days', 'active', '2026-11-30', '2026-12-06', '2026-11-30T00:00:00Z'
        );
        INSERT INTO coaching_check_ins (
          id, user_id, check_in_date, previous_calories, recommended_calories,
          expenditure_kcal, weight_trend_kg, is_accepted, status_note, created_at
        ) VALUES (
          'chk1', 'default_user', '2026-12-01T08:00:00Z', 2000.0, 1950.0,
          2450.0, 74.8, 1, 'ok', '2026-12-01T08:00:00Z'
        );
      ''');

        DatabaseMigrations.initializeAndMigrate(rawDb, isInMemory: true);
        expect(
          rawDb.select('PRAGMA user_version;').first.values.first,
          equals(10),
        );

        final foodRow = rawDb
            .select('SELECT * FROM foods WHERE id = 1001;')
            .first;
        expect(foodRow['diet_tags'], isNull);
        expect(foodRow['allergen_tags'], isNull);
        expect(foodRow['tags_verified'], equals(0));
        expect(foodRow['is_single_ingredient'], equals(0));

        final profileRow = rawDb
            .select("SELECT * FROM user_profile WHERE id = 'p1';")
            .first;
        expect(profileRow['allergies'], equals(''));

        final challengeRow = rawDb
            .select("SELECT * FROM weekly_challenges WHERE id = 'c1';")
            .first;
        expect(challengeRow['template_id'], isNull);
        expect(challengeRow['rule_kind'], equals('habit'));
        expect(challengeRow['rule_payload'], isNull);
        expect(challengeRow['hint_food_ids'], isNull);
        expect(challengeRow['is_wildcard'], equals(0));

        final checkInRow = rawDb
            .select("SELECT * FROM coaching_check_ins WHERE id = 'chk1';")
            .first;
        expect(checkInRow['signal_summary_json'], isNull);
        expect(checkInRow['applied_modifications_json'], isNull);
        expect(checkInRow['previous_program_json'], isNull);
        expect(checkInRow['previous_profile_json'], isNull);
        expect(checkInRow['previous_challenges_json'], isNull);

        final bioCols = rawDb
            .select("PRAGMA table_info('daily_biometrics');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(bioCols, isNotEmpty);
        expect(bioCols.contains('active_kcal'), isFalse);

        rawDb.close();
      },
    );

    test(
      'FoodDao.insertFood explicitly sets custom foods to NULL tags and unverified/non-single-ingredient',
      () {
        final appDb = AppDatabase.inMemory();
        const customFood = FoodItem(
          id: 90001,
          uuid: 'custom-food-uuid-1',
          name: 'Homemade Almond Shake',
          category: 'Beverages',
          region: 'Custom',
          caloriesPer100g: 150.0,
          proteinPer100g: 8.0,
          carbsPer100g: 12.0,
          fatPer100g: 7.0,
          fiberPer100g: 2.0,
          iconSvg: 'i10.svg',
          source: 'Custom',
          aliases: 'shake',
          isVerified: false,
        );

        appDb.insertFood(customFood);

        final row = appDb.rawDb
            .select('SELECT * FROM foods WHERE id = 90001;')
            .first;
        expect(row['diet_tags'], isNull);
        expect(row['allergen_tags'], isNull);
        expect(row['tags_verified'], equals(0));
        expect(row['is_single_ingredient'], equals(0));

        // Even if columns were somehow tagged earlier, updating via insertFood resets to NULL/0
        appDb.rawDb.execute(
          "UPDATE foods SET diet_tags = '|vegan|', allergen_tags = '|nuts|', tags_verified = 1, is_single_ingredient = 1 WHERE id = 90001;",
        );
        appDb.insertFood(customFood);
        final updatedRow = appDb.rawDb
            .select('SELECT * FROM foods WHERE id = 90001;')
            .first;
        expect(updatedRow['diet_tags'], isNull);
        expect(updatedRow['allergen_tags'], isNull);
        expect(updatedRow['tags_verified'], equals(0));
        expect(updatedRow['is_single_ingredient'], equals(0));

        appDb.close();
      },
    );

    test('BiometricsDao enforces tenant isolation across CRUD operations', () {
      final appDb = AppDatabase.inMemory();

      appDb.setUserId('user_alpha');
      appDb.biometricsDao.upsertDailySteps(
        '2026-12-01',
        8500,
        stepSource: 'health_connect',
      );
      appDb.biometricsDao.upsertDailySteps(
        '2026-12-02',
        10200,
        stepSource: 'com.sec.android.app.shealth',
      );

      appDb.setUserId('user_beta');
      appDb.biometricsDao.upsertDailySteps(
        '2026-12-01',
        4200,
        stepSource: 'google_fit',
      );

      // Verify user_beta only sees its own data
      final betaDay1 = appDb.biometricsDao.getDailySteps('2026-12-01');
      expect(betaDay1, isNotNull);
      expect(betaDay1!.steps, equals(4200));
      expect(betaDay1.stepSource, equals('google_fit'));
      expect(appDb.biometricsDao.getDailySteps('2026-12-02'), isNull);
      expect(
        appDb.biometricsDao.getStepsRange('2026-12-01', '2026-12-07').length,
        equals(1),
      );
      expect(
        appDb.biometricsDao.getDistinctStepSources(),
        equals(['google_fit']),
      );

      // Switch back to user_alpha and verify isolation + upsert overwrite
      appDb.setUserId('user_alpha');
      final alphaDay1 = appDb.biometricsDao.getDailySteps('2026-12-01');
      expect(alphaDay1, isNotNull);
      expect(alphaDay1!.steps, equals(8500));

      appDb.biometricsDao.upsertDailySteps(
        '2026-12-01',
        9100,
        stepSource: 'com.sec.android.app.shealth',
      );
      expect(
        appDb.biometricsDao.getDailySteps('2026-12-01')?.steps,
        equals(9100),
      );

      final alphaRange = appDb.biometricsDao.getStepsRange(
        '2026-12-01',
        '2026-12-07',
      );
      expect(alphaRange.map((e) => e.date).toList(), [
        '2026-12-01',
        '2026-12-02',
      ]);
      expect(alphaRange.map((e) => e.steps).toList(), [9100, 10200]);
      expect(
        appDb.biometricsDao.getDistinctStepSources(),
        equals(['com.sec.android.app.shealth']),
      );

      // Deleting user_alpha data preserves user_beta
      appDb.biometricsDao.deleteUserData();
      expect(
        appDb.biometricsDao.getStepsRange('2026-12-01', '2026-12-07'),
        isEmpty,
      );
      appDb.setUserId('user_beta');
      expect(
        appDb.biometricsDao.getDailySteps('2026-12-01')?.steps,
        equals(4200),
      );

      appDb.close();
    });

    test(
      'AppDatabase.open syncs v8 catalog tags, category fixups, and ref rows onto upgraded v7 DB >= 2400 foods while keeping custom foods untouched',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final tempDir = Directory.systemTemp.createTempSync(
          'sique_v7_v8_sync_',
        );
        final dbPath = p.join(tempDir.path, 'legacy_v7.db');

        try {
          final rawDb = sqlite3.open(dbPath);
          rawDb.execute('''
          CREATE TABLE foods (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uuid TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            region TEXT NOT NULL,
            calories REAL NOT NULL,
            protein REAL NOT NULL,
            carbs REAL NOT NULL,
            fat REAL NOT NULL,
            fiber REAL NOT NULL,
            icon_svg TEXT NOT NULL,
            source TEXT NOT NULL,
            aliases TEXT NOT NULL,
            is_verified INTEGER NOT NULL DEFAULT 1
          );
          CREATE TABLE portion_units (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            food_id INTEGER NOT NULL,
            unit_name TEXT NOT NULL,
            gram_weight REAL NOT NULL,
            is_default INTEGER NOT NULL DEFAULT 0
          );
        ''');

          for (var v = 1; v <= 7; v++) {
            DatabaseMigrations.applyStepForTest(rawDb, v);
          }

          // Seed 2405 pre-v8 catalog-style rows + catalog ref rows 98 & 5839 (with stale v7 category) + 1 user custom food
          rawDb.execute('BEGIN TRANSACTION;');
          final insertFoodStmt = rawDb.prepare('''
          INSERT INTO foods (
            id, uuid, name, category, region, calories, protein, carbs,
            fat, fiber, icon_svg, source, aliases, is_verified
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        ''');
          try {
            // 98: stale category 'Meat & Poultry' in pre-v8 catalog
            insertFoodStmt.execute([
              98,
              '4d164d55-b3ac-40a8-8da9-247385b89bff',
              'Boiled Egg Whole (Large)',
              'Meat & Poultry',
              'Pan-Indian',
              155.0,
              12.6,
              1.1,
              10.6,
              0.0,
              'i10.svg',
              'ICMR-NIN IFCT 2017',
              'egg boiled',
              1,
            ]);
            // 5839: Tofu Firm Plain
            insertFoodStmt.execute([
              5839,
              '6431bb26-b46e-4a8e-bd24-0a9312e465b3',
              'Tofu (Firm Plain) (Standard 100g)',
              'Vegetarian Curries',
              'Pan-Indian',
              76.0,
              8.0,
              1.9,
              4.8,
              0.3,
              'i10.svg',
              'ICMR_NIN_USDA',
              'tofu',
              1,
            ]);
            for (var i = 10000; i < 12405; i++) {
              insertFoodStmt.execute([
                i,
                'legacy-uuid-$i',
                'Legacy Food $i',
                'Misc',
                'Pan-Indian',
                100.0,
                3.0,
                15.0,
                2.0,
                1.0,
                'i10.svg',
                'COOKED_INDIAN',
                'legacy',
                1,
              ]);
            }
            // Custom user food
            insertFoodStmt.execute([
              999901,
              'user-custom-uuid-999901',
              'My Custom Eggless Cake',
              'Custom',
              'Custom',
              320.0,
              5.0,
              45.0,
              12.0,
              1.5,
              'i10.svg',
              'Custom',
              'cake',
              0,
            ]);
          } finally {
            insertFoodStmt.close();
          }

          // Seed food_nutrients (> 0) and barcode_cache (>= 20) to simulate pre-v8 full DB
          rawDb.execute(
            'INSERT INTO food_nutrients (food_id, nutrient_id, amount_per_100g) VALUES (98, 1, 1.8);',
          );
          final bcStmt = rawDb.prepare('''
          INSERT INTO barcode_cache (
            barcode, food_name, brand_name, serving_size_g, calories, protein,
            carbs, fat, fiber, micros_json, cached_at
          ) VALUES (?, ?, ?, 100, 100, 5, 10, 2, 1, NULL, '2026-11-01T00:00:00Z');
        ''');
          try {
            for (var b = 0; b < 22; b++) {
              bcStmt.execute(['89012345600$b', 'Barcode $b', 'Brand']);
            }
          } finally {
            bcStmt.close();
          }
          rawDb.execute('COMMIT;');
          rawDb.close();

          final upgradedAppDb = await AppDatabase.open(customPath: dbPath);
          try {
            final db = upgradedAppDb.rawDb;
            expect(
              db.select('PRAGMA user_version;').first.values.first,
              equals(10),
            );

            // 1. Category fixup & tags synced onto 98 and 5839
            final eggRow = db
                .select('SELECT * FROM foods WHERE id = 98;')
                .first;
            expect(eggRow['category'], equals('Dairy & Eggs'));
            expect(eggRow['diet_tags'], equals('|egg|'));
            expect(eggRow['tags_verified'], equals(1));
            expect(eggRow['is_single_ingredient'], equals(1));

            final tofuRow = db
                .select('SELECT * FROM foods WHERE id = 5839;')
                .first;
            expect(tofuRow['diet_tags'], equals('|vegan|vegetarian|'));
            expect(tofuRow['allergen_tags'], equals('|soy|'));
            expect(tofuRow['tags_verified'], equals(1));
            expect(tofuRow['is_single_ingredient'], equals(1));

            // 2. Newly seeded v8 reference rows (8158..8161) and their portions/nutrients synced
            final refRows = db.select(
              'SELECT id, tags_verified, is_single_ingredient FROM foods WHERE id IN (8158, 8159, 8160, 8161) ORDER BY id;',
            );
            expect(refRows.length, equals(4));
            for (final r in refRows) {
              expect(r['tags_verified'], equals(1));
              expect(r['is_single_ingredient'], equals(1));
            }
            final ragiPortions = db.select(
              'SELECT COUNT(*) AS cnt FROM portion_units WHERE food_id = 8158;',
            );
            expect((ragiPortions.first['cnt'] as num).toInt(), greaterThan(0));
            final ragiNutrients = db.select(
              'SELECT COUNT(*) AS cnt FROM food_nutrients WHERE food_id = 8158;',
            );
            expect((ragiNutrients.first['cnt'] as num).toInt(), greaterThan(0));

            // 3. User custom food remained untouched (NULL/0)
            final customRow = db
                .select('SELECT * FROM foods WHERE id = 999901;')
                .first;
            expect(customRow['diet_tags'], isNull);
            expect(customRow['allergen_tags'], isNull);
            expect(customRow['tags_verified'], equals(0));
            expect(customRow['is_single_ingredient'], equals(0));
          } finally {
            upgradedAppDb.close();
          }
        } finally {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        }
      },
    );
  });
}
