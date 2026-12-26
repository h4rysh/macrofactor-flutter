import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sique/data/local/dao/barcode_dao.dart';
import 'package:sique/data/local/dao/biometrics_dao.dart';
import 'package:sique/data/local/dao/body_measurements_dao.dart';
import 'package:sique/data/local/dao/challenges_dao.dart';
import 'package:sique/data/local/dao/challenges_query_helpers.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/data/local/dao/expenditure_dao.dart';
import 'package:sique/data/local/dao/fasting_dao.dart';
import 'package:sique/data/local/dao/food_dao.dart';
import 'package:sique/data/local/dao/nutrient_explorer_dao.dart';
import 'package:sique/data/local/dao/profile_dao.dart';
import 'package:sique/data/local/dao/recipes_dao.dart';
import 'package:sique/data/local/dao/settings_dao.dart';
import 'package:sique/data/local/dao/water_dao.dart';
import 'package:sique/data/local/dao/weight_dao.dart';
import 'package:sique/data/local/dao/workout_dao.dart';
import 'package:sique/data/local/database_migrations.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sqlite3/sqlite3.dart';

export 'app_database_coaching.dart';
export 'app_database_expenditure.dart';
export 'dao/barcode_dao.dart';
export 'dao/biometrics_dao.dart';
export 'dao/body_measurements_dao.dart';
export 'dao/challenges_dao.dart';
export 'dao/diary_tools_dao.dart';
export 'dao/expenditure_dao.dart';
export 'dao/fasting_dao.dart';
export 'dao/food_dao.dart';
export 'dao/profile_dao.dart';
export 'dao/recipes_dao.dart';
export 'dao/settings_dao.dart';
export 'dao/water_dao.dart';
export 'dao/weight_dao.dart';
export 'dao/workout_dao.dart';
export 'database_migrations.dart';
export 'database_schema.dart';

/// Exception thrown when [AppDatabase.open] fails to initialize or open persistent storage.
class DatabaseOpenException implements Exception {
  const DatabaseOpenException(this.message, [this.cause]);
  final String message;
  final Object? cause;

  @override
  String toString() =>
      'DatabaseOpenException: $message${cause != null ? ' (Cause: $cause)' : ''}';
}

/// Local high-performance SQLite database facade delegating to specialized DAOs.
class AppDatabase {
  AppDatabase(this._db, {this.isInMemory = false, this.dbPath})
      : foodDao = FoodDao(_db, dbPath: dbPath),
        weightDao = WeightDao(_db),
        profileDao = ProfileDao(_db),
        workoutDao = WorkoutDao(_db),
        expenditureDao = ExpenditureDao(_db),
        settingsDao = SettingsDao(_db),
        bodyMeasurementsDao = BodyMeasurementsDao(_db),
        challengesDao = ChallengesDao(_db),
        waterDao = WaterDao(_db),
        fastingDao = FastingDao(_db),
        recipesDao = RecipesDao(_db),
        barcodeDao = BarcodeDao(_db),
        diaryToolsDao = DiaryToolsDao(_db),
        biometricsDao = BiometricsDao(_db) {
    _wireDaoUserIds();
    final migrated =
        DatabaseMigrations.initializeAndMigrate(_db, isInMemory: isInMemory);
    if (migrated || isInMemory) {
      _initializeFtsAndTriggers();
      _initializeIndexes();
      _ensureMultiTenancySupport();
    }
  }

  /// Current version of the bundled `assets/database/foods_master.db` catalog.
  static const int currentCatalogVersion = 4;

  /// Key in `app_settings` tracking the synced bundled catalog version.
  static const String bundledCatalogVersionKey = 'bundled_catalog_version';

  final Database _db;
  final bool isInMemory;
  final String? dbPath;
  final FoodDao foodDao;
  final WeightDao weightDao;
  final ProfileDao profileDao;
  final WorkoutDao workoutDao;
  final ExpenditureDao expenditureDao;
  final SettingsDao settingsDao;
  final BodyMeasurementsDao bodyMeasurementsDao;
  final ChallengesDao challengesDao;
  final WaterDao waterDao;
  final FastingDao fastingDao;
  final RecipesDao recipesDao;
  final BarcodeDao barcodeDao;
  final DiaryToolsDao diaryToolsDao;
  final BiometricsDao biometricsDao;

  String _currentUserId = 'default_user';

  /// Active user tenant identifier (ISS-6-03, AUD-12).
  String get currentUserId => _currentUserId;
  set currentUserId(String value) {
    if (value.trim().isNotEmpty) {
      _currentUserId = value.trim();
      foodDao.userId = _currentUserId;
      weightDao.userId = _currentUserId;
      settingsDao.userId = _currentUserId;
      expenditureDao.userId = _currentUserId;
      workoutDao.userId = _currentUserId;
      profileDao.userId = _currentUserId;
      bodyMeasurementsDao.userId = _currentUserId;
      challengesDao.userId = _currentUserId;
      waterDao.userId = _currentUserId;
      fastingDao.userId = _currentUserId;
      recipesDao.userId = _currentUserId;
      barcodeDao.userId = _currentUserId;
      diaryToolsDao.userId = _currentUserId;
      biometricsDao.userId = _currentUserId;
    }
  }

  /// Sets active tenant user id for multi-user session isolation.
  void setUserId(String userId) => currentUserId = userId;

  /// One-time idempotent migration from legacy `'default_user'` tenant rows to
  /// an authenticated [targetUserId] when upgrading from pre-tenant-scoped builds
  /// or signing in from a fresh guest session.
  ///
  /// Only runs when [targetUserId] has no `user_profile` row and no
  /// `onboarding_completed` setting yet, preventing cross-tenant leakage.
  void migrateDefaultUserDataTo(String targetUserId) {
    if (targetUserId.isEmpty ||
        targetUserId == 'default_user' ||
        targetUserId == 'guest') {
      return;
    }

    const tenantTables = <String>[
      'food_logs',
      'weight_logs',
      'user_profile',
      'expenditure_history',
      'workout_sessions',
      'coaching_check_ins',
      'day_completions',
      'body_measurements',
      'weekly_challenges',
      'water_logs',
      'fasting_sessions',
      'custom_recipes',
      'repeat_items',
      'day_notes',
      'micro_goals',
      'daily_biometrics',
    ];

    final db = _db;
    final hasTargetProfile = db.select(
      'SELECT 1 FROM user_profile WHERE user_id = ? LIMIT 1;',
      [targetUserId],
    ).isNotEmpty;
    final hasTargetOnboarding = db.select(
      'SELECT 1 FROM app_settings WHERE key = ? LIMIT 1;',
      ['$targetUserId:onboarding_completed'],
    ).isNotEmpty;
    if (hasTargetProfile || hasTargetOnboarding) return;

    var hasDefaultData = false;
    for (final table in tenantTables) {
      final exists = db.select(
        "SELECT 1 FROM sqlite_master WHERE type='table' AND name = ?;",
        [table],
      ).isNotEmpty;
      if (!exists) continue;
      final row = db.select(
        'SELECT 1 FROM $table WHERE user_id = ? LIMIT 1;',
        ['default_user'],
      );
      if (row.isNotEmpty) {
        hasDefaultData = true;
        break;
      }
    }
    final defaultSettings = db.select(
      "SELECT key, value FROM app_settings WHERE key LIKE 'default_user:%';",
    );
    if (!hasDefaultData && defaultSettings.isEmpty) return;

    db.execute('BEGIN TRANSACTION;');
    try {
      for (final table in tenantTables) {
        final exists = db.select(
          "SELECT 1 FROM sqlite_master WHERE type='table' AND name = ?;",
          [table],
        ).isNotEmpty;
        if (!exists) continue;
        final stmt = db.prepare(
          'UPDATE OR IGNORE $table SET user_id = ? WHERE user_id = ?;',
        );
        try {
          stmt.execute([targetUserId, 'default_user']);
        } finally {
          stmt.dispose();
        }
      }
      final copySettingStmt = db.prepare('''
        INSERT OR IGNORE INTO app_settings (key, value)
        VALUES (?, ?);
      ''');
      try {
        for (final row in defaultSettings) {
          final key = row['key'] as String;
          final rawKey = key.substring('default_user:'.length);
          final value = row['value'] as String;
          copySettingStmt.execute(['$targetUserId:$rawKey', value]);
        }
      } finally {
        copySettingStmt.dispose();
      }
      db.execute('COMMIT;');
    } catch (e, st) {
      try {
        db.execute('ROLLBACK;');
      } catch (_) {}
      developer.log(
        'migrateDefaultUserDataTo failed for $targetUserId',
        name: 'AppDatabase',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }

  /// Underlying raw sqlite3 database handle for low-level or test operations.
  Database get rawDb => _db;

  void _wireDaoUserIds() {
    foodDao.userIdProvider = () => _currentUserId;
    weightDao.userIdProvider = () => _currentUserId;
    settingsDao.userIdProvider = () => _currentUserId;
    expenditureDao.userIdProvider = () => _currentUserId;
    workoutDao.userIdProvider = () => _currentUserId;
    profileDao.userIdProvider = () => _currentUserId;
    bodyMeasurementsDao.userIdProvider = () => _currentUserId;
    challengesDao.userIdProvider = () => _currentUserId;
    waterDao.userIdProvider = () => _currentUserId;
    fastingDao.userIdProvider = () => _currentUserId;
    recipesDao.userIdProvider = () => _currentUserId;
    barcodeDao.userIdProvider = () => _currentUserId;
    diaryToolsDao.userIdProvider = () => _currentUserId;
    biometricsDao.userIdProvider = () => _currentUserId;
  }

  /// Legacy initializer - retained for compatibility.
  void initUserTables() {
    _wireDaoUserIds();
    DatabaseMigrations.initializeAndMigrate(_db, isInMemory: true);
    _initializeFtsAndTriggers();
    _initializeIndexes();
    _ensureMultiTenancySupport();
  }

  /// Configures FTS5 full text search with Porter stemmer and synchronization triggers (ISS-3-02, ISS-8-06).
  void _initializeFtsAndTriggers() {
    try {
      final foodsTableCheck = _db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='foods';",
      );
      if (foodsTableCheck.isEmpty) return;

      final ftsCheck = _db.select(
        "SELECT sql FROM sqlite_master WHERE type='table' AND name='foods_fts';",
      );

      final hasFts = ftsCheck.isNotEmpty;
      final ftsSql = hasFts ? (ftsCheck.first['sql'] as String? ?? '') : '';
      final hasPorter = ftsSql.toLowerCase().contains('porter');

      if (!hasFts || !hasPorter) {
        if (hasFts) {
          _db.execute('DROP TABLE IF EXISTS foods_fts;');
        }
        _db.execute('''
          CREATE VIRTUAL TABLE IF NOT EXISTS foods_fts USING fts5(
            name, aliases, category, content='foods', content_rowid='id', tokenize='porter unicode61'
          );
        ''');
        try {
          _db.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');");
        } catch (e, st) {
          developer.log(
            'foods_fts rebuild note',
            name: 'AppDatabase',
            error: e,
            stackTrace: st,
          );
        }
      }

      // Always drop & recreate triggers when FTS table is rebuilt or an older
      // 4-column (`region`) trigger is still registered from a pre-v6 asset DB.
      final triggerCheck = _db.select(
        "SELECT sql FROM sqlite_master WHERE type='trigger' AND name='foods_ai';",
      );
      final triggerSql = triggerCheck.isNotEmpty
          ? (triggerCheck.first['sql'] as String? ?? '')
          : '';
      final triggerStale = triggerSql.contains('region') ||
          !triggerSql.contains('new.aliases') ||
          !hasFts ||
          !hasPorter;

      if (triggerStale) {
        _db.execute('DROP TRIGGER IF EXISTS foods_ai;');
        _db.execute('DROP TRIGGER IF EXISTS foods_ad;');
        _db.execute('DROP TRIGGER IF EXISTS foods_au;');
      }

      // Triggers to automatically synchronize foods_fts on all mutations (ISS-3-02, ISS-8-06)
      _db.execute('''
        CREATE TRIGGER IF NOT EXISTS foods_ai AFTER INSERT ON foods BEGIN
          INSERT INTO foods_fts(rowid, name, aliases, category) VALUES (new.id, new.name, new.aliases, new.category);
        END;
      ''');
      _db.execute('''
        CREATE TRIGGER IF NOT EXISTS foods_ad AFTER DELETE ON foods BEGIN
          INSERT INTO foods_fts(foods_fts, rowid, name, aliases, category) VALUES('delete', old.id, old.name, old.aliases, old.category);
        END;
      ''');
      _db.execute('''
        CREATE TRIGGER IF NOT EXISTS foods_au AFTER UPDATE ON foods BEGIN
          INSERT INTO foods_fts(foods_fts, rowid, name, aliases, category) VALUES('delete', old.id, old.name, old.aliases, old.category);
          INSERT INTO foods_fts(rowid, name, aliases, category) VALUES (new.id, new.name, new.aliases, new.category);
        END;
      ''');
    } catch (e, st) {
      developer.log(
        'FTS5 Porter stemmer triggers initialization note',
        name: 'AppDatabase',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Creates indexes on secondary lookup keys including portion_units(food_id) (ISS-8-07).
  void _initializeIndexes() {
    try {
      _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_portion_units_food_id ON portion_units(food_id);',
      );
      _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_food_logs_user_date ON food_logs(user_id, date, logged_at);',
      );
    } catch (e, st) {
      developer.log(
        'Failed to create indexes in _initializeIndexes',
        name: 'AppDatabase',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Ensures multi-tenancy user_id column and indices exist across user entity tables (ISS-6-03, AUD-12).
  void _ensureMultiTenancySupport() {
    final tables = [
      'food_logs',
      'weight_logs',
      'workout_sessions',
      'expenditure_history',
      'day_completions',
      'coaching_check_ins',
      'user_profile',
    ];

    for (final table in tables) {
      try {
        final tableCheck = _db.select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='$table';",
        );
        if (tableCheck.isEmpty) continue;

        final cols = _getTableColumns(table);
        if (!cols.contains('user_id')) {
          _db.execute(
            "ALTER TABLE $table ADD COLUMN user_id TEXT NOT NULL DEFAULT 'default_user';",
          );
        }
        _db.execute(
          'CREATE INDEX IF NOT EXISTS idx_${table}_user_id ON $table(user_id);',
        );
      } catch (e, st) {
        developer.log(
          'Multi-tenancy setup note for table $table',
          name: 'AppDatabase',
          error: e,
          stackTrace: st,
        );
      }
    }
  }

  /// Returns the lowercase column names for [tableName].
  /// Exposed for testing so PRAGMA errors can be verified to propagate cleanly.
  Set<String> getTableColumnsForTesting(String tableName) =>
      _getTableColumns(tableName);

  Set<String> _getTableColumns(String tableName) {
    final rows = _db.select("PRAGMA table_info('$tableName');");
    return rows.map((r) => (r['name'] as String).toLowerCase()).toSet();
  }

  // ==========================================
  // Food & Portion Forwarding Methods
  // ==========================================

  List<FoodItem> searchFoods(String query, {int limit = 30}) =>
      foodDao.searchFoods(query, limit: limit);

  Future<List<FoodItem>> searchFoodsAsync(String query, {int limit = 30}) =>
      foodDao.searchFoodsAsync(query, limit: limit);

  FoodItem? getFoodById(int id) => foodDao.getFoodById(id);

  List<PortionUnit> getPortionUnitsForFood(int foodId) =>
      foodDao.getPortionUnitsForFood(foodId);

  List<PortionUnit> getPortionUnits(int foodId) =>
      foodDao.getPortionUnitsForFood(foodId);

  void insertFood(FoodItem food) => foodDao.insertFood(food);

  void insertPortionUnit(PortionUnit unit) => foodDao.insertPortionUnit(unit);

  int insertFoodLog(FoodLogEntry entry) =>
      foodDao.insertFoodLog(entry, userId: _currentUserId);
  void updateFoodLog(FoodLogEntry entry) =>
      foodDao.updateFoodLog(entry, userId: _currentUserId);

  int restoreFoodLog(FoodLogEntry entry) =>
      foodDao.restoreFoodLog(entry, userId: _currentUserId);

  List<FoodLogEntry> getFoodLogsForDate(String date) =>
      foodDao.getFoodLogsForDate(date, userId: _currentUserId);

  void deleteFoodLog(int id) =>
      foodDao.deleteFoodLog(id, userId: _currentUserId);

  List<FoodLogEntry> getAllFoodLogs() =>
      foodDao.getAllFoodLogs(userId: _currentUserId);

  List<FoodItem> getRecentFoods({int limit = 10}) =>
      foodDao.getRecentFoods(limit: limit, userId: _currentUserId);

  Map<String, double> getDailyCalorieTotals() =>
      foodDao.getDailyCalorieTotals(userId: _currentUserId);

  Map<
          String,
          ({
            double calories,
            double protein,
            int mealSlotCount,
            int foodEntryCount,
          })>
      getDailyFoodLogSummaries() =>
          foodDao.getDailyFoodLogSummaries(userId: _currentUserId);

  Map<
      String,
      ({
        double calories,
        double protein,
        int mealSlotCount,
        int foodEntryCount,
      })> getDailyFoodLogSummariesInRange(
          String startDate, String endDate) =>
      foodDao.getDailyFoodLogSummariesInRange(
        startDate,
        endDate,
        userId: _currentUserId,
      );

  int getFoodCount() => foodDao.getFoodCount();

  // ==========================================
  // Weight Logging Forwarding Methods
  // ==========================================

  void insertWeightLog(
    String date,
    double scaleWeight,
    String? note, {
    String source = 'manual',
  }) =>
      weightDao.insertWeightLog(
        date,
        scaleWeight,
        note,
        source: source,
        userId: _currentUserId,
      );

  void insertScaleWeight(DateTime date, double weightKg, [String? note]) =>
      weightDao.insertScaleWeight(date, weightKg, note, _currentUserId);

  List<ScaleWeightEntry> getScaleWeights(String startDate, String endDate) =>
      weightDao.getScaleWeights(startDate, endDate, userId: _currentUserId);

  List<ScaleWeightEntry> getAllWeightLogs() =>
      weightDao.getAllWeightLogs(userId: _currentUserId);

  ScaleWeightEntry? getWeightLogForDate(String date) =>
      weightDao.getWeightLogForDate(date, userId: _currentUserId);

  List<ScaleWeightEntry> getWeightEntries({int limit = 90}) =>
      weightDao.getWeightEntries(limit: limit, userId: _currentUserId);

  void deleteWeightLogForDate(String date) =>
      weightDao.deleteWeightLogForDate(date, userId: _currentUserId);

  // ==========================================
  // User Profile & Preferences Forwarding Methods
  // ==========================================

  void saveUserProfile(UserProfile profile, {String? userId}) =>
      profileDao.saveUserProfile(profile, userId: userId ?? _currentUserId);

  UserProfile? getUserProfile({String? userId}) =>
      profileDao.getUserProfile(userId: userId ?? _currentUserId);

  String getSetting(String key, String defaultValue) =>
      settingsDao.getSetting(key, defaultValue, userId: _currentUserId);

  void setSetting(String key, String value) =>
      settingsDao.setSetting(key, value, userId: _currentUserId);

  Map<String, String> getAllSettings() =>
      settingsDao.getAllSettings(userId: _currentUserId);

  void saveAccountSession(UserAccount session) =>
      profileDao.saveAccountSession(session);

  UserAccount? getAccountSession() => profileDao.getAccountSession();

  void clearAccountSession() => profileDao.clearAccountSession();

  void clearAllData() {
    foodDao.invalidateFrequencyCache();
    profileDao.clearAllData();
  }

  void clearUserData(String userId) {
    foodDao.invalidateFrequencyCache(userId);
    profileDao.clearUserData(userId);
  }

  // ==========================================
  // Workout Sessions Forwarding Methods
  // ==========================================

  void insertWorkoutSessions(
    List<WorkoutSession> sessions, {
    bool manageTransaction = true,
  }) =>
      workoutDao.insertWorkoutSessions(
        sessions,
        userId: _currentUserId,
        manageTransaction: manageTransaction,
      );

  List<WorkoutSession> getAllWorkoutSessions() =>
      workoutDao.getAllWorkoutSessions(userId: _currentUserId);

  List<WorkoutSession> getWorkoutSessionsInRange(
          DateTime start, DateTime end) =>
      workoutDao.getWorkoutSessionsInRange(start, end, userId: _currentUserId);

  void deleteWorkoutSession(dynamic id) =>
      workoutDao.deleteWorkoutSession(id, userId: _currentUserId);

  /// Closes and disposes the database handle.
  void close() {
    _db.dispose();
  }

  /// Creates an in-memory SQLite database instance with food & user schemas.
  static AppDatabase inMemory() {
    final rawDb = sqlite3.openInMemory();
    rawDb.execute('''
      CREATE TABLE IF NOT EXISTS foods (
        id INTEGER PRIMARY KEY, uuid TEXT NOT NULL, name TEXT NOT NULL, category TEXT NOT NULL,
        region TEXT NOT NULL, calories REAL NOT NULL, protein REAL NOT NULL, carbs REAL NOT NULL,
        fat REAL NOT NULL, fiber REAL NOT NULL, icon_svg TEXT NOT NULL, source TEXT NOT NULL, aliases TEXT,
        is_verified INTEGER NOT NULL DEFAULT 1,
        diet_tags TEXT, allergen_tags TEXT, tags_verified INTEGER NOT NULL DEFAULT 0, is_single_ingredient INTEGER NOT NULL DEFAULT 0,
        created_by_user_id TEXT
      );
      CREATE TABLE IF NOT EXISTS portion_units (
        id INTEGER PRIMARY KEY AUTOINCREMENT, food_id INTEGER NOT NULL, unit_name TEXT NOT NULL,
        gram_weight REAL NOT NULL, is_default INTEGER NOT NULL DEFAULT 0
      );
      CREATE VIRTUAL TABLE IF NOT EXISTS foods_fts USING fts5(
        name, aliases, category, content='foods', content_rowid='id', tokenize='porter unicode61'
      );
    ''');
    final appDb = AppDatabase(rawDb, isInMemory: true);
    return appDb;
  }

  /// Opens the application database, bundling foods_master.db if first launch.
  /// Explicitly throws [DatabaseOpenException] on failure so callers know if open failed
  /// rather than silently falling back to an in-memory database.
  static Future<AppDatabase> open({String? customPath}) async {
    try {
      final String dbPath;
      if (customPath != null) {
        dbPath = customPath;
      } else {
        final docsDir = await getApplicationDocumentsDirectory();
        dbPath = p.join(docsDir.path, 'sique_local.db');
      }
      final file = File(dbPath);

      final existed = await file.exists();
      if (!existed) {
        final parentDir = file.parent;
        if (!await parentDir.exists()) {
          await parentDir.create(recursive: true);
        }

        final data = await rootBundle.load('assets/database/foods_master.db');
        final bytes =
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        final tmpFile = File(
          '$dbPath.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        try {
          await tmpFile.writeAsBytes(bytes, flush: true);
          await tmpFile.rename(dbPath);
        } catch (_) {
          if (await tmpFile.exists()) {
            await tmpFile.delete();
          }
          rethrow;
        }
      }

      final rawDb = sqlite3.open(dbPath);
      final appDb = AppDatabase(rawDb, dbPath: dbPath);
      if (existed) {
        await _syncBundledMasterCatalogIfStale(rawDb, file.parent.path);
      } else {
        _writeBundledCatalogVersion(rawDb, currentCatalogVersion);
      }
      return appDb;
    } catch (e, st) {
      developer.log(
        'AppDatabase.open failed to open persistent SQLite database; throwing explicitly',
        name: 'AppDatabase',
        error: e,
        stackTrace: st,
      );
      throw DatabaseOpenException('Failed to open database: $e', e);
    }
  }

  static int _readBundledCatalogVersion(Database db) {
    final rows = db.select(
      'SELECT value FROM app_settings WHERE key = ? LIMIT 1;',
      [bundledCatalogVersionKey],
    );
    if (rows.isNotEmpty) {
      final parsed = int.tryParse((rows.first['value'] as String?) ?? '');
      if (parsed != null) return parsed;
    }

    // Legacy v8 databases pre-dating explicit bundled_catalog_version.
    final foodCount =
        (db.select('SELECT COUNT(*) AS cnt FROM foods;').first['cnt'] as num)
            .toInt();
    final nutrientFactCount = (db
            .select('SELECT COUNT(*) AS cnt FROM food_nutrients;')
            .first['cnt'] as num)
        .toInt();
    final barcodeCount = (db
            .select('SELECT COUNT(*) AS cnt FROM barcode_cache;')
            .first['cnt'] as num)
        .toInt();
    final verifiedTagCount = (db
            .select(
                'SELECT COUNT(*) AS cnt FROM foods WHERE tags_verified = 1;')
            .first['cnt'] as num)
        .toInt();
    if (foodCount >= 2400 &&
        nutrientFactCount > 0 &&
        barcodeCount >= 20 &&
        verifiedTagCount > 0) {
      return 1;
    }
    return 0;
  }

  static void _writeBundledCatalogVersion(Database db, int version) {
    final stmt = db.prepare('''
      INSERT INTO app_settings (key, value)
      VALUES (?, ?)
      ON CONFLICT(key) DO UPDATE SET value = excluded.value;
    ''');
    try {
      stmt.execute([bundledCatalogVersionKey, version.toString()]);
    } finally {
      stmt.dispose();
    }
  }

  /// Synchronizes [db] against a master catalog SQLite file at [masterDbPath]
  /// when `bundled_catalog_version < currentCatalogVersion`.
  ///
  /// Returns `true` if a catalog upgrade sync was executed, `false` if already
  /// up to date.
  static bool syncBundledMasterCatalogFromFile(
    Database db,
    String masterDbPath,
  ) {
    final storedVersion = _readBundledCatalogVersion(db);
    if (storedVersion >= currentCatalogVersion) {
      return false;
    }

    var attached = false;
    try {
      final escaped = masterDbPath.replaceAll("'", "''");
      db.execute("ATTACH DATABASE '$escaped' AS master_cat;");
      attached = true;

      db.execute('BEGIN TRANSACTION;');
      try {
        db.execute('''
          INSERT OR IGNORE INTO foods (
            id, uuid, name, category, region, calories, protein, carbs,
            fat, fiber, icon_svg, source, aliases, is_verified,
            diet_tags, allergen_tags, tags_verified, is_single_ingredient
          )
          SELECT
            id, uuid, name, category, region, calories, protein, carbs,
            fat, fiber, icon_svg, source, aliases, is_verified,
            diet_tags, allergen_tags, tags_verified, is_single_ingredient
          FROM master_cat.foods
          WHERE id > 0;
        ''');
        // Back-propagate catalog metadata, region, icons, aliases, visibility,
        // and verified tags ONLY onto matching bundled catalog rows (id + uuid)
        // so user custom foods remain untouched.
        db.execute('''
          UPDATE foods
          SET
            name = COALESCE(
              (SELECT m.name FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              name
            ),
            category = COALESCE(
              (SELECT m.category FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              category
            ),
            region = COALESCE(
              (SELECT m.region FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              region
            ),
            icon_svg = COALESCE(
              (SELECT m.icon_svg FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              icon_svg
            ),
            aliases = COALESCE(
              (SELECT m.aliases FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              aliases
            ),
            calories = COALESCE(
              (SELECT m.calories FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              calories
            ),
            protein = COALESCE(
              (SELECT m.protein FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              protein
            ),
            carbs = COALESCE(
              (SELECT m.carbs FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              carbs
            ),
            fat = COALESCE(
              (SELECT m.fat FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              fat
            ),
            fiber = COALESCE(
              (SELECT m.fiber FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              fiber
            ),
            is_verified = COALESCE(
              (SELECT m.is_verified FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              is_verified
            ),
            diet_tags = (SELECT m.diet_tags FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
            allergen_tags = (SELECT m.allergen_tags FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
            tags_verified = COALESCE(
              (SELECT m.tags_verified FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              tags_verified
            ),
            is_single_ingredient = COALESCE(
              (SELECT m.is_single_ingredient FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid),
              is_single_ingredient
            )
          WHERE foods.id > 0 AND foods.created_by_user_id IS NULL AND EXISTS (
            SELECT 1 FROM master_cat.foods m WHERE m.id = foods.id AND m.uuid = foods.uuid
          );
        ''');
        db.execute('DELETE FROM portion_units WHERE food_id > 0;');
        db.execute('''
          INSERT INTO portion_units (
            food_id, unit_name, gram_weight, is_default
          )
          SELECT food_id, unit_name, gram_weight, is_default
          FROM master_cat.portion_units
          WHERE food_id > 0;
        ''');
        db.execute('''
          INSERT INTO nutrient_definitions (
            id, slug, display_name, category, unit,
            default_rda_male, default_rda_female, upper_tolerable_limit
          )
          SELECT
            id, slug, display_name, category, unit,
            default_rda_male, default_rda_female, upper_tolerable_limit
          FROM master_cat.nutrient_definitions
          WHERE true
          ON CONFLICT(id) DO UPDATE SET
            slug = excluded.slug,
            display_name = excluded.display_name,
            category = excluded.category,
            unit = excluded.unit,
            default_rda_male = excluded.default_rda_male,
            default_rda_female = excluded.default_rda_female,
            upper_tolerable_limit = excluded.upper_tolerable_limit;
        ''');
        db.execute('DELETE FROM food_nutrients WHERE food_id > 0;');
        db.execute('''
          INSERT INTO food_nutrients (
            food_id, nutrient_id, amount_per_100g
          )
          SELECT food_id, nutrient_id, amount_per_100g
          FROM master_cat.food_nutrients
          WHERE food_id > 0;
        ''');
        db.execute('''
          INSERT INTO barcode_cache (
            barcode, food_name, brand_name, serving_size_g, calories,
            protein, carbs, fat, fiber, micros_json, cached_at
          )
          SELECT
            barcode, food_name, brand_name, serving_size_g, calories,
            protein, carbs, fat, fiber, micros_json, cached_at
          FROM master_cat.barcode_cache
          WHERE true
          ON CONFLICT(barcode) DO UPDATE SET
            food_name = excluded.food_name,
            brand_name = excluded.brand_name,
            serving_size_g = excluded.serving_size_g,
            calories = excluded.calories,
            protein = excluded.protein,
            carbs = excluded.carbs,
            fat = excluded.fat,
            fiber = excluded.fiber,
            micros_json = excluded.micros_json,
            cached_at = excluded.cached_at
          WHERE excluded.cached_at >= barcode_cache.cached_at;
        ''');
        db.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');");
        _writeBundledCatalogVersion(db, currentCatalogVersion);
        db.execute('COMMIT;');
        return true;
      } catch (_) {
        try {
          db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in syncBundledMasterCatalogFromFile',
            name: 'AppDatabase',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
        rethrow;
      }
    } finally {
      if (attached) {
        try {
          db.execute('DETACH DATABASE master_cat;');
        } catch (detachErr, detachSt) {
          developer.log(
            'DETACH master_cat failed in syncBundledMasterCatalogFromFile',
            name: 'AppDatabase',
            error: detachErr,
            stackTrace: detachSt,
          );
        }
      }
    }
  }

  /// Incrementally merges newly bundled foods, portion units, sparse
  /// micronutrients, and retail barcodes from `assets/database/foods_master.db`
  /// when `bundled_catalog_version < currentCatalogVersion`.
  static Future<void> _syncBundledMasterCatalogIfStale(
    Database db,
    String parentDirPath,
  ) async {
    File? tempAssetFile;
    try {
      if (_readBundledCatalogVersion(db) >= currentCatalogVersion) {
        return;
      }

      final tempPath = p.join(parentDirPath, 'sique_master_sync.tmp.db');
      tempAssetFile = File(tempPath);
      final data = await rootBundle.load('assets/database/foods_master.db');
      final bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      await tempAssetFile.writeAsBytes(bytes, flush: true);

      syncBundledMasterCatalogFromFile(db, tempPath);
    } catch (e, st) {
      developer.log(
        'Master catalog upgrade sync skipped/failed',
        name: 'AppDatabase',
        error: e,
        stackTrace: st,
      );
    } finally {
      if (tempAssetFile != null && await tempAssetFile.exists()) {
        try {
          await tempAssetFile.delete();
        } catch (delErr, delSt) {
          developer.log(
            'Temp catalog cleanup failed',
            name: 'AppDatabase',
            error: delErr,
            stackTrace: delSt,
          );
        }
      }
    }
  }

  /// Returns true when the bundled `foods` catalog table exists in SQLite.
  bool get hasFoodsTable => _db
      .select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
      )
      .isNotEmpty;

  /// Loads rolling 36-biomarker intake and RDA coverage for [windowDays].
  ({double coveragePct, List<BiomarkerSummary> items}) loadNutrientWindow({
    required int windowDays,
    required bool isFemale,
    required DateTime referenceDate,
    String? userId,
  }) =>
      NutrientExplorerDao.loadWindow(
        _db,
        userId: userId ?? currentUserId,
        windowDays: windowDays,
        isFemale: isFemale,
        referenceDate: referenceDate,
      );

  /// Loads top contributing foods for [nutrientId] over [windowDays].
  List<NutrientFoodContributor> loadNutrientTopContributors({
    required int nutrientId,
    required int windowDays,
    required DateTime referenceDate,
    String? userId,
  }) =>
      NutrientExplorerDao.topContributors(
        _db,
        userId: userId ?? currentUserId,
        nutrientId: nutrientId,
        windowDays: windowDays,
        referenceDate: referenceDate,
      );

  /// Loads wildcard challenge overlap records for Kalman sync.
  List<WildcardOverlapRow> loadWildcardOverlapRows({String? userId}) =>
      ChallengesQueryHelpers.loadWildcardOverlapRows(
        _db,
        userId: userId ?? currentUserId,
      );

  /// Returns dismissed challenge template IDs for [weekStartIso].
  Set<String> loadDismissedChallengeTemplatesForWeek(
    String weekStartIso, {
    String? userId,
  }) =>
      ChallengesQueryHelpers.loadDismissedTemplateIdsForWeek(
        _db,
        userId: userId ?? currentUserId,
        weekStartIso: weekStartIso,
      );

  /// Returns true if a challenge row with [challengeId] exists for [userId].
  bool challengeIdExists(String challengeId, {String? userId}) =>
      ChallengesQueryHelpers.challengeIdExists(
        _db,
        userId: userId ?? currentUserId,
        challengeId: challengeId,
      );

  /// Runs V2 adaptive challenge generation using the local foods catalog when
  /// present, keeping `rawDb` encapsulated inside the data layer.
  List<WeeklyChallengeModel> generateAdaptiveChallengesV2({
    MinedDeficitMetricsV2? metrics,
    AllDataWeeklySnapshot? snapshot,
    required DateTime weekStart,
    String? userId,
    double proteinTargetG = 150.0,
    double? dailyCalorieTargetKcal,
    GoalType? goalType,
    String? dietType,
    Set<String>? allergies,
    int plannedWorkoutDays = 3,
    bool? extremeWildcardsEnabled,
    Set<String>? retiredTemplateIds,
    Set<String>? excludedTemplateIds,
    List<ChallengeTemplateSpec>? catalog,
    int limit = 3,
  }) =>
      ChallengeGenerationService.generateAdaptiveChallengesV2(
        metrics: metrics,
        snapshot: snapshot,
        db: hasFoodsTable ? _db : null,
        weekStart: weekStart,
        userId: userId ?? currentUserId,
        proteinTargetG: proteinTargetG,
        dailyCalorieTargetKcal: dailyCalorieTargetKcal,
        goalType: goalType,
        dietType: dietType,
        allergies: allergies,
        plannedWorkoutDays: plannedWorkoutDays,
        extremeWildcardsEnabled: extremeWildcardsEnabled,
        retiredTemplateIds: retiredTemplateIds,
        excludedTemplateIds: excludedTemplateIds,
        catalog: catalog,
        limit: limit,
      );
}
