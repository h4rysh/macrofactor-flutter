import 'dart:developer' as developer;
import 'dart:isolate';
import 'package:sique/data/local/dao/food_dao_mappers.dart';
import 'package:sique/data/local/dao/food_search_filter_sql.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/nutrition/food_search_ranker.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

/// Data Access Object managing foods catalog, portion units, full-text search, and multi-tenant food logs.
class FoodDao {
  FoodDao(this._db,
      {this.userId = 'default_user',
      String Function()? userIdProvider,
      this.dbPath})
      : _userIdProvider = userIdProvider {
    _ensureIndexes();
  }

  final CommonDatabase _db;
  final String? dbPath;
  String userId;
  String Function()? _userIdProvider;

  set userIdProvider(String Function()? provider) => _userIdProvider = provider;

  /// Active tenant user id for multi-tenant data scoping.
  String get effectiveUserId =>
      _userIdProvider != null ? _userIdProvider!() : userId;

  /// Ensures SQLite indexes on portion_units and multi-tenant food_logs exist.
  void _ensureIndexes() {
    try {
      _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_portion_units_food_id ON portion_units(food_id);',
      );
      _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_food_logs_user_date ON food_logs(user_id, date, logged_at);',
      );
    } catch (e, st) {
      developer.log(
        '_ensureIndexes note in FoodDao',
        name: 'FoodDao',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Sanitizes an input search string for SQLite FTS5 by stripping control operators
  /// and enclosing each tokenized search term in double quotes, escaping internal quotes as `""`
  /// to prevent FTS5 syntax crashes on boolean keywords (e.g. AND, OR, NOT) or malformed quotes.
  static String sanitizeFts5Query(String query) {
    final cleaned =
        query.replaceAll(RegExp(r'''[*^~:(){}\[\]+\-?]'''), ' ').trim();
    if (cleaned.isEmpty) return '';

    final words =
        cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';

    return words.map((w) {
      final safe = w.replaceAll('"', '""');
      return '"$safe"*';
    }).join(' ');
  }

  /// Asynchronously searches foods off the main UI thread via worker isolate.
  Future<List<FoodItem>> searchFoodsAsync(
    String query, {
    int limit = 30,
    String? userId,
  }) async {
    final uid = userId ?? effectiveUserId;
    final path = dbPath;
    if (path != null && path.isNotEmpty) {
      try {
        return await Isolate.run(
          () => _isolateSearchFoods(path, query, limit, uid),
        );
      } catch (e, st) {
        developer.log(
          'Worker isolate search failed; falling back to local query',
          name: 'FoodDao',
          error: e,
          stackTrace: st,
        );
      }
    }
    return searchFoods(query, limit: limit, userId: uid);
  }

  /// Asynchronously searches foods with SQL-level filter predicates applied BEFORE `LIMIT`.
  Future<List<FoodItem>> searchFoodsFilteredAsync(
    String query, {
    String filterKey = 'all',
    int limit = 60,
    String? userId,
  }) async {
    final uid = userId ?? effectiveUserId;
    final path = dbPath;
    if (path != null && path.isNotEmpty) {
      try {
        return await Isolate.run(
          () => _isolateSearchFoodsFiltered(path, query, filterKey, limit, uid),
        );
      } catch (e, st) {
        developer.log(
          'Filtered worker isolate search failed; falling back to local query',
          name: 'FoodDao',
          error: e,
          stackTrace: st,
        );
      }
    }
    return searchFoodsFiltered(
      query,
      filterKey: filterKey,
      limit: limit,
      userId: uid,
    );
  }

  static List<FoodItem> _isolateSearchFoodsFiltered(
    String path,
    String query,
    String filterKey,
    int limit,
    String userId,
  ) {
    final isolateDb = sqlite3.open(path);
    try {
      isolateDb.execute('PRAGMA busy_timeout = 5000;');
      isolateDb.execute('PRAGMA query_only = ON;');
      final dao = FoodDao(isolateDb, dbPath: path, userId: userId);
      return dao.searchFoodsFiltered(
        query,
        filterKey: filterKey,
        limit: limit,
        userId: userId,
      );
    } finally {
      isolateDb.dispose();
    }
  }

  static List<FoodItem> _isolateSearchFoods(
    String path,
    String query,
    int limit,
    String userId,
  ) {
    final isolateDb = sqlite3.open(path);
    try {
      isolateDb.execute('PRAGMA busy_timeout = 5000;');
      isolateDb.execute('PRAGMA query_only = ON;');
      final dao = FoodDao(isolateDb, dbPath: path, userId: userId);
      return dao.searchFoods(query, limit: limit, userId: userId);
    } finally {
      isolateDb.dispose();
    }
  }

  Map<int, int> _loadUserFoodFrequencyMap(String uid) {
    CommonPreparedStatement? stmt;
    try {
      final prepared = _db.prepare(
        'SELECT food_id, COUNT(*) AS cnt FROM food_logs WHERE user_id = ? GROUP BY food_id;',
      );
      stmt = prepared;
      final map = <int, int>{};
      for (final row in prepared.select([uid])) {
        final fid = row['food_id'] as int?;
        final cnt = row['cnt'] as int?;
        if (fid != null && cnt != null && cnt > 0) {
          map[fid] = cnt;
        }
      }
      return map;
    } on SqliteException {
      return const {};
    } finally {
      stmt?.dispose();
    }
  }

  /// Searches foods using SQLite FTS5 with operator escaping and rank ordering, falling back to LIKE.
  /// Guarantees prepared statement disposal in try/finally (ISS-8-04).
  List<FoodItem> searchFoods(String query, {int limit = 30, String? userId}) {
    final uid = userId ?? effectiveUserId;
    final safeLimit = limit < 1 ? 1 : limit;
    final freqMap = _loadUserFoodFrequencyMap(uid);
    final ftsQuery = sanitizeFts5Query(query);
    if (ftsQuery.isEmpty && query.trim().isEmpty) {
      final stmt = _db.prepare(
        'SELECT * FROM foods WHERE is_verified >= 0 AND (created_by_user_id IS NULL OR created_by_user_id = ?);',
      );
      try {
        final result = stmt.select([uid]);
        final ranked = FoodSearchRanker.rank(
          result.map(_mapFoodRow).toList(),
          '',
          frequencyMap: freqMap,
        );
        return ranked.take(safeLimit).toList();
      } finally {
        stmt.dispose();
      }
    }

    if (ftsQuery.isNotEmpty) {
      try {
        final candidateLimit = safeLimit < 120 ? 120 : safeLimit;
        final ftsStmt = _db.prepare('''
          SELECT f.* FROM foods f
          JOIN foods_fts fts ON f.id = fts.rowid
          WHERE foods_fts MATCH ? AND f.is_verified >= 0
            AND (f.created_by_user_id IS NULL OR f.created_by_user_id = ?)
          ORDER BY fts.rank, f.is_verified DESC, f.id ASC
          LIMIT ?;
        ''');
        try {
          final result = ftsStmt.select([ftsQuery, uid, candidateLimit]);
          if (result.isNotEmpty) {
            final ranked = FoodSearchRanker.rank(
              result.map(_mapFoodRow).toList(),
              query,
              frequencyMap: freqMap,
            );
            return ranked.take(safeLimit).toList();
          }
        } finally {
          ftsStmt.dispose();
        }
      } on SqliteException catch (e, st) {
        developer.log(
          'FTS search failed; falling back to LIKE',
          name: 'FoodDao',
          error: e,
          stackTrace: st,
        );
      }
    }

    final rawTokens =
        query.replaceAll(RegExp(r'''['"*\(\)\-\+\:]'''), ' ').trim();
    if (rawTokens.isEmpty) return const [];
    final escaped = rawTokens
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final likePattern = '%$escaped%';
    final fallbackStmt = _db.prepare('''
      SELECT * FROM foods
      WHERE is_verified >= 0
        AND (created_by_user_id IS NULL OR created_by_user_id = ?)
        AND (name LIKE ? ESCAPE '\\' OR aliases LIKE ? ESCAPE '\\' OR category LIKE ? ESCAPE '\\')
      ORDER BY is_verified DESC, name ASC
      LIMIT ?;
    ''');
    try {
      final fallbackResult = fallbackStmt
          .select([uid, likePattern, likePattern, likePattern, safeLimit]);
      return fallbackResult.map(_mapFoodRow).toList();
    } finally {
      fallbackStmt.dispose();
    }
  }

  /// Retrieves user-added custom foods (excluding bundled catalog entries),
  /// scoped to [userId] (or active tenant) while retaining legacy unowned rows (`NULL`).
  List<FoodItem> getCustomFoods({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM foods
      WHERE (
        source NOT IN (
          'COOKED_GLOBAL',
          'COOKED_INDIAN',
          'ICMR-NIN IFCT 2017',
          'ICMR_NIN_USDA',
          'Recipe Estimate'
        ) OR id < 0
      )
      AND (created_by_user_id IS NULL OR created_by_user_id = ?)
      ORDER BY id ASC;
    ''');
    try {
      return stmt.select([uid]).map(_mapFoodRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Gets a specific food item by its ID with portion units.
  FoodItem? getFoodById(int id) {
    final stmt = _db.prepare('SELECT * FROM foods WHERE id = ? LIMIT 1;');
    try {
      final result = stmt.select([id]);
      if (result.isEmpty) return null;
      return _mapFoodRow(result.first);
    } finally {
      stmt.dispose();
    }
  }

  /// Fetches portion units for a given food.
  List<PortionUnit> getPortionUnitsForFood(int foodId) {
    final stmt = _db.prepare('''
      SELECT * FROM portion_units WHERE food_id = ? ORDER BY is_default DESC, id ASC;
    ''');
    try {
      final result = stmt.select([foodId]);
      return result.map((row) {
        return PortionUnit(
          id: row['id'] as int,
          foodId: row['food_id'] as int,
          unitName: row['unit_name'] as String,
          gramWeight: (row['gram_weight'] as num).toDouble(),
          isDefault: (row['is_default'] as int) == 1,
        );
      }).toList();
    } finally {
      stmt.dispose();
    }
  }

  static const Set<String> _catalogSources = {
    'COOKED_GLOBAL',
    'COOKED_INDIAN',
    'ICMR-NIN IFCT 2017',
    'ICMR_NIN_USDA',
    'Recipe Estimate',
  };

  /// Inserts a FoodItem into the database and updates FTS index.
  ///
  /// Custom/user-added foods explicitly persist `diet_tags = NULL`,
  /// `allergen_tags = NULL`, `tags_verified = 0`, and `is_single_ingredient = 0`
  /// so unknown semantics are preserved for strict diet/allergen filtering.
  /// Custom foods (`id < 0` or non-catalog source) record [created_by_user_id]
  /// for multi-tenant isolation during account switching and `clearUserData()`.
  void insertFood(FoodItem food, {String? userId}) {
    final isCustom = food.id < 0 || !_catalogSources.contains(food.source);
    final ownerUid = isCustom ? (userId ?? effectiveUserId) : null;
    final stmt = _db.prepare('''
      INSERT INTO foods (
        id, uuid, name, category, region, calories, protein, carbs,
        fat, fiber, icon_svg, source, aliases, is_verified,
        diet_tags, allergen_tags, tags_verified, is_single_ingredient,
        created_by_user_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL, 0, 0, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        category = excluded.category,
        region = excluded.region,
        calories = excluded.calories,
        protein = excluded.protein,
        carbs = excluded.carbs,
        fat = excluded.fat,
        fiber = excluded.fiber,
        icon_svg = excluded.icon_svg,
        source = excluded.source,
        aliases = excluded.aliases,
        is_verified = excluded.is_verified,
        diet_tags = NULL,
        allergen_tags = NULL,
        tags_verified = 0,
        is_single_ingredient = 0,
        created_by_user_id = COALESCE(excluded.created_by_user_id, foods.created_by_user_id)
      WHERE foods.created_by_user_id IS NULL
         OR foods.created_by_user_id = excluded.created_by_user_id;
    ''');
    try {
      stmt.execute([
        food.id,
        food.uuid,
        food.name,
        food.category,
        food.region,
        food.caloriesPer100g,
        food.proteinPer100g,
        food.carbsPer100g,
        food.fatPer100g,
        food.fiberPer100g,
        food.iconSvg,
        food.source,
        food.aliases,
        food.isVerified ? 1 : 0,
        ownerUid,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Inserts a portion unit for a food item.
  void insertPortionUnit(PortionUnit unit) {
    if (unit.id <= 0) {
      final stmt = _db.prepare('''
        INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default)
        VALUES (?, ?, ?, ?);
      ''');
      try {
        stmt.execute([
          unit.foodId,
          unit.unitName,
          unit.gramWeight,
          unit.isDefault ? 1 : 0,
        ]);
      } finally {
        stmt.dispose();
      }
      return;
    }

    final stmt = _db.prepare('''
      INSERT INTO portion_units (id, food_id, unit_name, gram_weight, is_default)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        food_id = excluded.food_id,
        unit_name = excluded.unit_name,
        gram_weight = excluded.gram_weight,
        is_default = excluded.is_default;
    ''');
    try {
      stmt.execute([
        unit.id,
        unit.foodId,
        unit.unitName,
        unit.gramWeight,
        unit.isDefault ? 1 : 0,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Logs a food entry scoped to user_id.
  int insertFoodLog(FoodLogEntry entry, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      INSERT INTO food_logs (
        user_id, date, meal_type, food_id, food_name, serving_quantity,
        unit_name, gram_weight, calories, protein, carbs,
        fat, fiber, oil_modifier, logged_at, icon_svg
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
    ''');
    try {
      stmt.execute([
        uid,
        entry.date,
        entry.mealType.name,
        entry.foodId,
        entry.foodName,
        entry.servingQuantity,
        entry.unitName,
        entry.gramWeight,
        entry.calories,
        entry.protein,
        entry.carbs,
        entry.fat,
        entry.fiber,
        entry.oilModifier.name,
        entry.loggedAt.toIso8601String(),
        entry.iconSvg,
      ]);
      return _db.lastInsertRowId;
    } finally {
      stmt.dispose();
    }
  }

  /// Atomically updates an existing food log entry in-place by id and user_id.
  void updateFoodLog(FoodLogEntry entry, {String? userId}) {
    final id = entry.id;
    if (id == null) {
      throw ArgumentError('Cannot update a FoodLogEntry without an id.');
    }
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      UPDATE food_logs SET
        date = ?,
        meal_type = ?,
        food_id = ?,
        food_name = ?,
        serving_quantity = ?,
        unit_name = ?,
        gram_weight = ?,
        calories = ?,
        protein = ?,
        carbs = ?,
        fat = ?,
        fiber = ?,
        oil_modifier = ?,
        logged_at = ?,
        icon_svg = ?
      WHERE id = ? AND user_id = ?;
    ''');
    try {
      stmt.execute([
        entry.date,
        entry.mealType.name,
        entry.foodId,
        entry.foodName,
        entry.servingQuantity,
        entry.unitName,
        entry.gramWeight,
        entry.calories,
        entry.protein,
        entry.carbs,
        entry.fat,
        entry.fiber,
        entry.oilModifier.name,
        entry.loggedAt.toIso8601String(),
        entry.iconSvg,
        id,
        uid,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Restores a previously deleted food entry, preserving its original id,
  /// date, and timestamp scoped to user_id.
  int restoreFoodLog(FoodLogEntry entry, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    if (entry.id == null) {
      return insertFoodLog(entry, userId: uid);
    }
    final stmt = _db.prepare('''
      INSERT INTO food_logs (
        id, user_id, date, meal_type, food_id, food_name, serving_quantity,
        unit_name, gram_weight, calories, protein, carbs,
        fat, fiber, oil_modifier, logged_at, icon_svg
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        date = excluded.date,
        meal_type = excluded.meal_type,
        food_id = excluded.food_id,
        food_name = excluded.food_name,
        serving_quantity = excluded.serving_quantity,
        unit_name = excluded.unit_name,
        gram_weight = excluded.gram_weight,
        calories = excluded.calories,
        protein = excluded.protein,
        carbs = excluded.carbs,
        fat = excluded.fat,
        fiber = excluded.fiber,
        oil_modifier = excluded.oil_modifier,
        logged_at = excluded.logged_at,
        icon_svg = excluded.icon_svg
      WHERE food_logs.user_id = excluded.user_id;
    ''');
    try {
      stmt.execute([
        entry.id,
        uid,
        entry.date,
        entry.mealType.name,
        entry.foodId,
        entry.foodName,
        entry.servingQuantity,
        entry.unitName,
        entry.gramWeight,
        entry.calories,
        entry.protein,
        entry.carbs,
        entry.fat,
        entry.fiber,
        entry.oilModifier.name,
        entry.loggedAt.toIso8601String(),
        entry.iconSvg,
      ]);
      return entry.id!;
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves all logged food items for a date (YYYY-MM-DD) scoped to user_id.
  List<FoodLogEntry> getFoodLogsForDate(String date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM food_logs WHERE user_id = ? AND date = ? ORDER BY logged_at ASC, id ASC;
    ''');
    try {
      final result = stmt.select([uid, date]);
      return result.map(_mapFoodLogEntryRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Deletes a food log entry by id.
  void deleteFoodLog(int id, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt =
        _db.prepare('DELETE FROM food_logs WHERE id = ? AND user_id = ?;');
    try {
      stmt.execute([id, uid]);
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves distinct recently logged foods scoped to user_id without loading full history.
  List<FoodItem> getRecentFoods({int limit = 10, String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT f.*
      FROM foods f
      INNER JOIN (
        SELECT food_id, MAX(logged_at) AS last_logged
        FROM food_logs
        WHERE user_id = ?
        GROUP BY food_id
        ORDER BY last_logged DESC
        LIMIT ?
      ) recent ON f.id = recent.food_id
      ORDER BY recent.last_logged DESC;
    ''');
    try {
      final result = stmt.select([uid, limit]);
      return result.map(_mapFoodRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves all logged food entries across all dates scoped to user_id.
  List<FoodLogEntry> getAllFoodLogs({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM food_logs WHERE user_id = ? ORDER BY date DESC, logged_at DESC;
    ''');
    try {
      final result = stmt.select([uid]);
      return result.map(_mapFoodLogEntryRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Returns total count of indexed foods.
  int getFoodCount() {
    try {
      final stmt = _db.prepare('SELECT COUNT(*) as count FROM foods;');
      try {
        final result = stmt.select();
        return (result.first['count'] as num).toInt();
      } finally {
        stmt.dispose();
      }
    } on SqliteException catch (e, st) {
      developer.log(
        'Failed to get food count',
        name: 'FoodDao',
        error: e,
        stackTrace: st,
      );
      return 0;
    }
  }

  /// Returns total logged calories mapped by date string 'YYYY-MM-DD' scoped to user_id.
  Map<String, double> getDailyCalorieTotals({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT date, SUM(calories) as total_cals
      FROM food_logs
      WHERE user_id = ?
      GROUP BY date;
    ''');
    try {
      final result = stmt.select([uid]);
      final map = <String, double>{};
      for (final row in result) {
        map[row['date'] as String] = (row['total_cals'] as num).toDouble();
      }
      return map;
    } finally {
      stmt.dispose();
    }
  }

  /// Returns daily logged calories, protein, distinct meal slot count, and entry count
  /// mapped by date string 'YYYY-MM-DD' strictly within `[startDate .. endDate]`
  /// scoped to user_id.
  Map<
      String,
      ({
        double calories,
        double protein,
        int mealSlotCount,
        int foodEntryCount,
      })> getDailyFoodLogSummariesInRange(
    String startDate,
    String endDate, {
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT date,
             SUM(calories) as total_cals,
             SUM(protein) as total_protein,
             COUNT(DISTINCT LOWER(meal_type)) as meal_slots,
             COUNT(*) as entry_count
      FROM food_logs
      WHERE user_id = ? AND date BETWEEN ? AND ?
      GROUP BY date;
    ''');
    try {
      final result = stmt.select([uid, startDate, endDate]);
      final map = <String,
          ({
        double calories,
        double protein,
        int mealSlotCount,
        int foodEntryCount,
      })>{};
      for (final row in result) {
        final date = row['date'] as String;
        map[date] = (
          calories: (row['total_cals'] as num?)?.toDouble() ?? 0.0,
          protein: (row['total_protein'] as num?)?.toDouble() ?? 0.0,
          mealSlotCount: (row['meal_slots'] as num?)?.toInt() ?? 0,
          foodEntryCount: (row['entry_count'] as num?)?.toInt() ?? 0,
        );
      }
      return map;
    } finally {
      stmt.dispose();
    }
  }

  /// Returns daily logged calories, protein, distinct meal slot count, and entry count
  /// mapped by date string 'YYYY-MM-DD' scoped to user_id.
  Map<
      String,
      ({
        double calories,
        double protein,
        int mealSlotCount,
        int foodEntryCount,
      })> getDailyFoodLogSummaries({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT date,
             SUM(calories) as total_cals,
             SUM(protein) as total_protein,
             COUNT(DISTINCT LOWER(meal_type)) as meal_slots,
             COUNT(*) as entry_count
      FROM food_logs
      WHERE user_id = ?
      GROUP BY date;
    ''');
    try {
      final result = stmt.select([uid]);
      final map = <String,
          ({
        double calories,
        double protein,
        int mealSlotCount,
        int foodEntryCount,
      })>{};
      for (final row in result) {
        map[row['date'] as String] = (
          calories: (row['total_cals'] as num?)?.toDouble() ?? 0.0,
          protein: (row['total_protein'] as num?)?.toDouble() ?? 0.0,
          mealSlotCount: (row['meal_slots'] as num?)?.toInt() ?? 0,
          foodEntryCount: (row['entry_count'] as num?)?.toInt() ?? 0,
        );
      }
      return map;
    } finally {
      stmt.dispose();
    }
  }

  FoodItem _mapFoodRow(Row row) => FoodDaoMappers.mapFoodRow(
        row,
        loadPortionUnits: getPortionUnitsForFood,
      );

  FoodLogEntry _mapFoodLogEntryRow(Row row) =>
      FoodDaoMappers.mapFoodLogEntryRow(row);

  /// Inserts [entries] atomically inside a single SQLite transaction.
  List<int> insertFoodLogsBatch(
    List<FoodLogEntry> entries, {
    String? userId,
  }) {
    if (entries.isEmpty) return const [];
    final insertedIds = <int>[];
    _db.execute('BEGIN TRANSACTION;');
    try {
      for (final entry in entries) {
        insertedIds.add(insertFoodLog(entry, userId: userId));
      }
      _db.execute('COMMIT;');
      return insertedIds;
    } catch (_) {
      try {
        _db.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed in insertFoodLogsBatch',
          name: 'FoodDao',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  /// Deletes food logs by [ids] atomically inside a single SQLite transaction
  /// when [manageTransaction] is true.
  void deleteFoodLogsBatch(
    List<int> ids, {
    String? userId,
    bool manageTransaction = true,
  }) {
    if (ids.isEmpty) return;
    if (manageTransaction) {
      _db.execute('BEGIN TRANSACTION;');
    }
    try {
      for (final id in ids) {
        deleteFoodLog(id, userId: userId);
      }
      if (manageTransaction) {
        _db.execute('COMMIT;');
      }
    } catch (_) {
      if (manageTransaction) {
        try {
          _db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in deleteFoodLogsBatch',
            name: 'FoodDao',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
      }
      rethrow;
    }
  }

  /// Searches foods applying [filterKey] predicates in SQLite before `LIMIT`.
  List<FoodItem> searchFoodsFiltered(
    String query, {
    String filterKey = 'all',
    int limit = 60,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final safeLimit = limit.clamp(1, 200);
    final trimmed = query.trim();
    final freqMap = _loadUserFoodFrequencyMap(uid);
    if (trimmed.isEmpty) {
      final predicate = FoodSearchFilterSql.buildFilterPredicate(filterKey, '');
      final stmt = _db.prepare(
        'SELECT * FROM foods WHERE is_verified >= 0 AND (created_by_user_id IS NULL OR created_by_user_id = ?) AND ($predicate);',
      );
      try {
        final ranked = FoodSearchRanker.rank(
          stmt.select([uid]).map(_mapFoodRow).toList(),
          '',
          frequencyMap: freqMap,
        );
        return ranked.take(safeLimit).toList();
      } finally {
        stmt.dispose();
      }
    }

    final sanitized = sanitizeFts5Query(trimmed);
    if (sanitized.isNotEmpty) {
      final ftsPredicate =
          FoodSearchFilterSql.buildFilterPredicate(filterKey, 'f');
      try {
        final candidateLimit = safeLimit < 150 ? 150 : safeLimit;
        final ftsStmt = _db.prepare('''
          SELECT f.* FROM foods f
          INNER JOIN foods_fts ON f.id = foods_fts.rowid
          WHERE foods_fts MATCH ? AND f.is_verified >= 0
            AND (f.created_by_user_id IS NULL OR f.created_by_user_id = ?)
            AND ($ftsPredicate)
          ORDER BY bm25(foods_fts) ASC, f.is_verified DESC, f.id ASC
          LIMIT ?;
        ''');
        try {
          final rows = ftsStmt.select([sanitized, uid, candidateLimit]);
          if (rows.isNotEmpty) {
            final ranked = FoodSearchRanker.rank(
              rows.map(_mapFoodRow).toList(),
              trimmed,
              frequencyMap: freqMap,
            );
            return ranked.take(safeLimit).toList();
          }
        } finally {
          ftsStmt.dispose();
        }
      } catch (e, st) {
        developer.log(
          'FTS5 filtered search fallback to LIKE',
          name: 'FoodDao',
          error: e,
          stackTrace: st,
        );
      }
    }

    final tokens = trimmed
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .take(4)
        .toList();
    if (tokens.isEmpty) return const [];

    final likeClauses = <String>[];
    final args = <Object?>[uid];
    for (final tok in tokens) {
      final pattern = '%${FoodSearchFilterSql.escapeLikeToken(tok)}%';
      likeClauses.add(
        "(LOWER(name) LIKE ? ESCAPE '\\' OR LOWER(aliases) LIKE ? ESCAPE '\\' OR LOWER(category) LIKE ? ESCAPE '\\')",
      );
      args.addAll([pattern, pattern, pattern]);
    }
    args.add(safeLimit);

    final predicate = FoodSearchFilterSql.buildFilterPredicate(filterKey, '');
    final stmt = _db.prepare('''
      SELECT * FROM foods
      WHERE is_verified >= 0
        AND (created_by_user_id IS NULL OR created_by_user_id = ?)
        AND ${likeClauses.join(' AND ')} AND ($predicate)
      ORDER BY is_verified DESC, name ASC
      LIMIT ?;
    ''');
    try {
      return stmt.select(args).map(_mapFoodRow).toList();
    } finally {
      stmt.dispose();
    }
  }
}
