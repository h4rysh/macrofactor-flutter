import 'dart:developer' as developer;
import 'dart:isolate';
import 'dart:math' as math;
import 'package:sique/data/local/dao/food_dao_mappers.dart';
import 'package:sique/data/local/dao/food_search_filter_sql.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/nutrition/food_search_ranker.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

final math.Random _uuidRng = math.Random.secure();

String _generateSyncUuidV4() {
  final bytes = List<int>.generate(16, (_) => _uuidRng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
      '${hex(bytes[4])}${hex(bytes[5])}-'
      '${hex(bytes[6])}${hex(bytes[7])}-'
      '${hex(bytes[8])}${hex(bytes[9])}-'
      '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
}

/// Data Access Object managing foods catalog, portion units, full-text search, and multi-tenant food logs.
class FoodDao {
  FoodDao(
    this._db, {
    this.userId = 'default_user',
    this._userIdProvider,
    this.dbPath,
    Map<int, int>? initialFreqMap,
  }) {
    if (initialFreqMap != null) {
      _freqCacheByUser[userId] = initialFreqMap;
    }
  }

  final CommonDatabase _db;
  final String? dbPath;
  String userId;
  String Function()? _userIdProvider;
  final Map<String, Map<int, int>> _freqCacheByUser = {};

  void invalidateFrequencyCache([String? userId]) {
    if (userId != null) {
      _freqCacheByUser.remove(userId);
    } else {
      _freqCacheByUser.clear();
    }
  }

  set userIdProvider(String Function()? provider) => _userIdProvider = provider;

  /// Active tenant user id for multi-tenant data scoping.
  String get effectiveUserId =>
      _userIdProvider != null ? _userIdProvider!() : userId;

  /// Sanitizes an input search string for SQLite FTS5 by stripping control operators
  /// and enclosing each tokenized search term in double quotes, escaping internal quotes as `""`
  /// to prevent FTS5 syntax crashes on boolean keywords (e.g. AND, OR, NOT) or malformed quotes.
  static String sanitizeFts5Query(String query) {
    final cleaned = query
        .replaceAll(RegExp(r'''[*^~:(){}\[\]+\-?]'''), ' ')
        .trim();
    if (cleaned.isEmpty) return '';

    final words = cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';

    return words
        .map((w) {
          final safe = w.replaceAll('"', '""');
          return '"$safe"*';
        })
        .join(' ');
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
      final freqMap = _loadUserFoodFrequencyMap(uid);
      try {
        return await Isolate.run(
          () => _isolateSearchFoods(path, query, limit, uid, freqMap),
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
      final freqMap = _loadUserFoodFrequencyMap(uid);
      try {
        return await Isolate.run(
          () => _isolateSearchFoodsFiltered(
            path,
            query,
            filterKey,
            limit,
            uid,
            freqMap,
          ),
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
    Map<int, int> freqMap,
  ) {
    final isolateDb = sqlite3.open(path);
    try {
      isolateDb.execute('PRAGMA busy_timeout = 5000;');
      isolateDb.execute('PRAGMA query_only = ON;');
      final dao = FoodDao(
        isolateDb,
        dbPath: path,
        userId: userId,
        initialFreqMap: freqMap,
      );
      return dao.searchFoodsFiltered(
        query,
        filterKey: filterKey,
        limit: limit,
        userId: userId,
      );
    } finally {
      isolateDb.close();
    }
  }

  static List<FoodItem> _isolateSearchFoods(
    String path,
    String query,
    int limit,
    String userId,
    Map<int, int> freqMap,
  ) {
    final isolateDb = sqlite3.open(path);
    try {
      isolateDb.execute('PRAGMA busy_timeout = 5000;');
      isolateDb.execute('PRAGMA query_only = ON;');
      final dao = FoodDao(
        isolateDb,
        dbPath: path,
        userId: userId,
        initialFreqMap: freqMap,
      );
      return dao.searchFoods(query, limit: limit, userId: userId);
    } finally {
      isolateDb.close();
    }
  }

  Map<int, int> _loadUserFoodFrequencyMap(String uid) {
    final cached = _freqCacheByUser[uid];
    if (cached != null) return cached;
    CommonPreparedStatement? stmt;
    try {
      final prepared = _db.prepare(
        'SELECT food_id, COUNT(*) AS cnt FROM food_logs WHERE user_id = ? AND deleted_at IS NULL GROUP BY food_id;',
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
      _freqCacheByUser[uid] = map;
      return map;
    } on SqliteException catch (e, st) {
      developer.log(
        'Failed to load food frequency cache',
        name: 'FoodDao',
        error: e,
        stackTrace: st,
      );
      return const {};
    } finally {
      stmt?.close();
    }
  }

  static const String _popularStaplesFtsQuery =
      '"masala chai" OR "filter coffee" OR "steamed white rice" OR roti OR '
      'chapati OR phulka OR "boiled egg" OR omelette OR idli OR dosa OR '
      '"dal tadka" OR "chicken breast" OR "chicken curry" OR paneer OR curd OR '
      'poha OR upma OR sambar OR banana OR oats OR "whey protein" OR paratha OR '
      'biryani OR khichdi OR rajma OR chole OR samosa OR vada OR milk OR apple OR '
      'almonds OR "peanut butter" OR bread';

  List<FoodItem> _loadEmptyBrowseCandidates({
    required String uid,
    required Map<int, int> freqMap,
    required int safeLimit,
    String filterKey = 'all',
    String? filterPredicate,
  }) {
    final byId = <int, FoodItem>{};
    final hasFilter =
        filterKey != 'all' &&
        filterPredicate != null &&
        filterPredicate.isNotEmpty;
    final predSuffix = hasFilter ? ' AND ($filterPredicate)' : '';

    // 1. User's top frequent foods (up to 60)
    if (freqMap.isNotEmpty) {
      final topIds = freqMap.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final ids = topIds.take(60).map((e) => e.key).toList();
      final placeholders = List.filled(ids.length, '?').join(',');
      final freqStmt = _db.prepare(
        'SELECT * FROM foods WHERE id IN ($placeholders) AND is_verified >= 0 AND (created_by_user_id IS NULL OR created_by_user_id = ?)$predSuffix;',
      );
      try {
        for (final row in freqStmt.select([...ids, uid])) {
          final item = _mapFoodRowShallow(row);
          byId[item.id] = item;
        }
      } finally {
        freqStmt.close();
      }
    }

    // 2. Curated popular Indian staples via bounded FTS5 query (up to 200)
    try {
      final ftsPred = hasFilter
          ? ' AND (${FoodSearchFilterSql.buildFilterPredicate(filterKey, 'f')})'
          : '';
      final ftsStmt = _db.prepare('''
        SELECT f.* FROM foods_fts fts
        JOIN foods f ON f.id = fts.rowid
        WHERE foods_fts MATCH ? AND f.is_verified >= 0
          AND (f.created_by_user_id IS NULL OR f.created_by_user_id = ?)$ftsPred
        ORDER BY bm25(foods_fts)
        LIMIT 200;
      ''');
      try {
        for (final row in ftsStmt.select([_popularStaplesFtsQuery, uid])) {
          final item = _mapFoodRowShallow(row);
          byId.putIfAbsent(item.id, () => item);
        }
      } finally {
        ftsStmt.close();
      }
    } on SqliteException catch (_) {
      // FTS table may be absent in minimal unit-test databases; fallback below handles it.
    }

    // 3. Bounded fallback ordered by verification status & catalog ID
    final fallbackLimit = math.max(200, safeLimit * 4);
    final stmt = _db.prepare(
      'SELECT * FROM foods WHERE is_verified >= 0 AND (created_by_user_id IS NULL OR created_by_user_id = ?)$predSuffix ORDER BY is_verified DESC, id ASC LIMIT ?;',
    );
    try {
      for (final row in stmt.select([uid, fallbackLimit])) {
        final item = _mapFoodRowShallow(row);
        byId.putIfAbsent(item.id, () => item);
      }
    } finally {
      stmt.close();
    }

    final ranked = FoodSearchRanker.rank(
      byId.values.toList(),
      '',
      frequencyMap: freqMap,
    );
    return _attachPortionUnitsBatch(ranked.take(safeLimit).toList());
  }

  /// Searches foods using SQLite FTS5 with operator escaping and rank ordering, falling back to LIKE.
  /// Ranks and slices candidates BEFORE batch-loading `portion_units` to avoid N+1 SQLite storms.
  List<FoodItem> searchFoods(String query, {int limit = 30, String? userId}) {
    final uid = userId ?? effectiveUserId;
    final safeLimit = limit < 1 ? 1 : limit;
    final freqMap = _loadUserFoodFrequencyMap(uid);
    final ftsQuery = sanitizeFts5Query(query);
    if (ftsQuery.isEmpty && query.trim().isEmpty) {
      return _loadEmptyBrowseCandidates(
        uid: uid,
        freqMap: freqMap,
        safeLimit: safeLimit,
      );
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
              result.map(_mapFoodRowShallow).toList(),
              query,
              frequencyMap: freqMap,
            );
            return _attachPortionUnitsBatch(ranked.take(safeLimit).toList());
          }
        } finally {
          ftsStmt.close();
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

    final rawTokens = query
        .replaceAll(RegExp(r'''['"*\(\)\-\+\:]'''), ' ')
        .trim();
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
      final fallbackResult = fallbackStmt.select([
        uid,
        likePattern,
        likePattern,
        likePattern,
        safeLimit,
      ]);
      return _attachPortionUnitsBatch(
        fallbackResult.map(_mapFoodRowShallow).toList(),
      );
    } finally {
      fallbackStmt.close();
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
      final rows = stmt.select([uid]).map(_mapFoodRowShallow).toList();
      return _attachPortionUnitsBatch(rows);
    } finally {
      stmt.close();
    }
  }

  /// Gets a specific food item by its ID with portion units, scoped to tenant for custom foods.
  FoodItem? getFoodById(int id, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      'SELECT * FROM foods WHERE id = ? AND (id > 0 OR created_by_user_id IS NULL OR created_by_user_id = ?) LIMIT 1;',
    );
    try {
      final result = stmt.select([id, uid]);
      if (result.isEmpty) return null;
      return _mapFoodRow(result.first);
    } finally {
      stmt.close();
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
      stmt.close();
    }
  }

  static const Set<String> _catalogSources = {
    'COOKED_GLOBAL',
    'COOKED_INDIAN',
    'ICMR-NIN IFCT 2017',
    'ICMR_NIN_USDA',
    'Recipe Estimate',
  };

  /// Inserts a FoodItem into the database and preserves dietary/allergen tags.
  ///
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
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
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
        diet_tags = excluded.diet_tags,
        allergen_tags = excluded.allergen_tags,
        tags_verified = excluded.tags_verified,
        is_single_ingredient = excluded.is_single_ingredient,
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
        food.dietTags,
        food.allergenTags,
        isCustom ? 0 : (food.tagsVerified == 1 ? 1 : 0),
        food.isSingleIngredient == 1 ? 1 : 0,
        ownerUid,
      ]);
    } finally {
      stmt.close();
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
        stmt.close();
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
      stmt.close();
    }
  }

  /// Logs a food entry scoped to user_id.
  int insertFoodLog(FoodLogEntry entry, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final syncUuid = (entry.syncUuid != null && entry.syncUuid!.isNotEmpty)
        ? entry.syncUuid!
        : _generateSyncUuidV4();
    final updatedAt = (entry.updatedAt ?? DateTime.now().toUtc())
        .toUtc()
        .toIso8601String();
    final stmt = _db.prepare('''
      INSERT INTO food_logs (
        user_id, date, meal_type, food_id, food_name, serving_quantity,
        unit_name, gram_weight, calories, protein, carbs,
        fat, fiber, oil_modifier, logged_at, icon_svg, sync_uuid, updated_at, deleted_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL);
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
        syncUuid,
        updatedAt,
      ]);
      _freqCacheByUser.remove(uid);
      return _db.lastInsertRowId;
    } finally {
      stmt.close();
    }
  }

  /// Atomically updates an existing food log entry in-place by id and user_id.
  void updateFoodLog(FoodLogEntry entry, {String? userId}) {
    final id = entry.id;
    if (id == null) {
      throw ArgumentError('Cannot update a FoodLogEntry without an id.');
    }
    final uid = userId ?? effectiveUserId;
    final nowIso = DateTime.now().toUtc().toIso8601String();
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
        icon_svg = ?,
        updated_at = ?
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
        nowIso,
        id,
        uid,
      ]);
      _freqCacheByUser.remove(uid);
    } finally {
      stmt.close();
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
        fat, fiber, oil_modifier, logged_at, icon_svg, sync_uuid, updated_at, deleted_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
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
        icon_svg = excluded.icon_svg,
        sync_uuid = COALESCE(excluded.sync_uuid, food_logs.sync_uuid),
        updated_at = excluded.updated_at,
        deleted_at = NULL
      WHERE food_logs.user_id = excluded.user_id;
    ''');
    try {
      final syncUuid = (entry.syncUuid != null && entry.syncUuid!.isNotEmpty)
          ? entry.syncUuid!
          : _generateSyncUuidV4();
      final updatedAt = (entry.updatedAt ?? DateTime.now().toUtc())
          .toUtc()
          .toIso8601String();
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
        syncUuid,
        updatedAt,
      ]);
      _freqCacheByUser.remove(uid);
      return entry.id!;
    } finally {
      stmt.close();
    }
  }

  /// Retrieves all logged food items for a date (YYYY-MM-DD) scoped to user_id.
  List<FoodLogEntry> getFoodLogsForDate(String date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM food_logs
      WHERE user_id = ? AND date = ? AND deleted_at IS NULL
      ORDER BY logged_at ASC, id ASC;
    ''');
    try {
      final result = stmt.select([uid, date]);
      return result.map(_mapFoodLogEntryRow).toList();
    } finally {
      stmt.close();
    }
  }

  /// Soft-deletes a food log entry by id (records `deleted_at` tombstone)
  /// so offline deletions do not resurrect on cloud hydration.
  void deleteFoodLog(int id, {String? userId, bool hardDelete = false}) {
    final uid = userId ?? effectiveUserId;
    if (hardDelete) {
      final stmt = _db.prepare(
        'DELETE FROM food_logs WHERE id = ? AND user_id = ?;',
      );
      try {
        stmt.execute([id, uid]);
        _freqCacheByUser.remove(uid);
      } finally {
        stmt.close();
      }
      return;
    }
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final stmt = _db.prepare('''
      UPDATE food_logs
      SET deleted_at = ?, updated_at = ?
      WHERE id = ? AND user_id = ?;
    ''');
    try {
      stmt.execute([nowIso, nowIso, id, uid]);
      _freqCacheByUser.remove(uid);
    } finally {
      stmt.close();
    }
  }

  /// Returns `sync_uuid` tombstones for soft-deleted food logs on [date].
  Set<String> getDeletedFoodLogSyncUuidsForDate(String date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT sync_uuid FROM food_logs
      WHERE user_id = ? AND date = ? AND deleted_at IS NOT NULL AND sync_uuid IS NOT NULL;
    ''');
    try {
      final result = <String>{};
      for (final row in stmt.select([uid, date])) {
        final u = row['sync_uuid'] as String?;
        if (u != null && u.isNotEmpty) result.add(u);
      }
      return result;
    } finally {
      stmt.close();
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
        WHERE user_id = ? AND deleted_at IS NULL
        GROUP BY food_id
        ORDER BY last_logged DESC
        LIMIT ?
      ) recent ON f.id = recent.food_id
      WHERE f.created_by_user_id IS NULL OR f.created_by_user_id = ?
      ORDER BY recent.last_logged DESC;
    ''');
    try {
      final result = stmt.select([uid, limit, uid]);
      return _attachPortionUnitsBatch(result.map(_mapFoodRowShallow).toList());
    } finally {
      stmt.close();
    }
  }

  /// Retrieves all logged food entries across all dates scoped to user_id.
  List<FoodLogEntry> getAllFoodLogs({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM food_logs WHERE user_id = ? AND deleted_at IS NULL ORDER BY date DESC, logged_at DESC;
    ''');
    try {
      final result = stmt.select([uid]);
      return result.map(_mapFoodLogEntryRow).toList();
    } finally {
      stmt.close();
    }
  }

  /// Returns total count of active food logs scoped to user_id without loading rows.
  int countFoodLogs({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      'SELECT COUNT(*) AS cnt FROM food_logs WHERE user_id = ? AND deleted_at IS NULL;',
    );
    try {
      return (stmt.select([uid]).first['cnt'] as num).toInt();
    } finally {
      stmt.close();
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
        stmt.close();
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
      WHERE user_id = ? AND deleted_at IS NULL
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
      stmt.close();
    }
  }

  /// Returns daily logged calories, protein, distinct meal slot count, and entry count
  /// mapped by date string 'YYYY-MM-DD' strictly within `[startDate .. endDate]`
  /// scoped to user_id.
  Map<
    String,
    ({double calories, double protein, int mealSlotCount, int foodEntryCount})
  >
  getDailyFoodLogSummariesInRange(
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
      WHERE user_id = ? AND deleted_at IS NULL AND date BETWEEN ? AND ?
      GROUP BY date;
    ''');
    try {
      final result = stmt.select([uid, startDate, endDate]);
      final map =
          <
            String,
            ({
              double calories,
              double protein,
              int mealSlotCount,
              int foodEntryCount,
            })
          >{};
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
      stmt.close();
    }
  }

  /// Returns daily logged calories, protein, distinct meal slot count, and entry count
  /// mapped by date string 'YYYY-MM-DD' scoped to user_id.
  Map<
    String,
    ({double calories, double protein, int mealSlotCount, int foodEntryCount})
  >
  getDailyFoodLogSummaries({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT date,
             SUM(calories) as total_cals,
             SUM(protein) as total_protein,
             COUNT(DISTINCT LOWER(meal_type)) as meal_slots,
             COUNT(*) as entry_count
      FROM food_logs
      WHERE user_id = ? AND deleted_at IS NULL
      GROUP BY date;
    ''');
    try {
      final result = stmt.select([uid]);
      final map =
          <
            String,
            ({
              double calories,
              double protein,
              int mealSlotCount,
              int foodEntryCount,
            })
          >{};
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
      stmt.close();
    }
  }

  FoodItem _mapFoodRow(Row row) =>
      FoodDaoMappers.mapFoodRow(row, loadPortionUnits: getPortionUnitsForFood);

  FoodItem _mapFoodRowShallow(Row row) =>
      FoodDaoMappers.mapFoodRow(row, loadPortionUnits: (_) => const []);

  /// Batch-loads `portion_units` for all [foods] in chunked `IN (...)` queries
  /// (eliminating per-row N+1 SQLite queries during search and browse).
  List<FoodItem> _attachPortionUnitsBatch(List<FoodItem> foods) {
    if (foods.isEmpty) return <FoodItem>[];
    const chunkSize = 200;
    final unitsByFoodId = <int, List<PortionUnit>>{};
    final ids = foods.map((f) => f.id).toSet().toList(growable: false);

    for (var i = 0; i < ids.length; i += chunkSize) {
      final end = (i + chunkSize < ids.length) ? i + chunkSize : ids.length;
      final chunk = ids.sublist(i, end);
      final placeholders = List.filled(chunk.length, '?').join(',');
      final stmt = _db.prepare(
        'SELECT * FROM portion_units WHERE food_id IN ($placeholders) ORDER BY is_default DESC, id ASC;',
      );
      try {
        for (final row in stmt.select(chunk)) {
          final fid = row['food_id'] as int;
          unitsByFoodId
              .putIfAbsent(fid, () => [])
              .add(
                PortionUnit(
                  id: row['id'] as int,
                  foodId: fid,
                  unitName: row['unit_name'] as String,
                  gramWeight: (row['gram_weight'] as num).toDouble(),
                  isDefault: (row['is_default'] as int) == 1,
                ),
              );
        }
      } finally {
        stmt.close();
      }
    }

    return foods
        .map(
          (f) => FoodItem(
            id: f.id,
            uuid: f.uuid,
            name: f.name,
            category: f.category,
            region: f.region,
            caloriesPer100g: f.caloriesPer100g,
            proteinPer100g: f.proteinPer100g,
            carbsPer100g: f.carbsPer100g,
            fatPer100g: f.fatPer100g,
            fiberPer100g: f.fiberPer100g,
            iconSvg: f.iconSvg,
            source: f.source,
            aliases: f.aliases,
            portionUnits: unitsByFoodId[f.id] ?? const [],
            isVerified: f.isVerified,
            dietTags: f.dietTags,
            allergenTags: f.allergenTags,
            tagsVerified: f.tagsVerified,
            isSingleIngredient: f.isSingleIngredient,
          ),
        )
        .toList(growable: false);
  }

  FoodLogEntry _mapFoodLogEntryRow(Row row) =>
      FoodDaoMappers.mapFoodLogEntryRow(row);

  /// Inserts [entries] atomically inside a single SQLite transaction
  /// when [manageTransaction] is true.
  List<int> insertFoodLogsBatch(
    List<FoodLogEntry> entries, {
    String? userId,
    bool manageTransaction = true,
  }) {
    if (entries.isEmpty) return const [];
    final insertedIds = <int>[];
    if (manageTransaction) _db.execute('BEGIN TRANSACTION;');
    try {
      for (final entry in entries) {
        insertedIds.add(insertFoodLog(entry, userId: userId));
      }
      if (manageTransaction) _db.execute('COMMIT;');
      return insertedIds;
    } catch (_) {
      if (manageTransaction) {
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
      return _loadEmptyBrowseCandidates(
        uid: uid,
        freqMap: freqMap,
        safeLimit: safeLimit,
        filterKey: filterKey,
        filterPredicate: predicate,
      );
    }

    final sanitized = sanitizeFts5Query(trimmed);
    if (sanitized.isNotEmpty) {
      final ftsPredicate = FoodSearchFilterSql.buildFilterPredicate(
        filterKey,
        'f',
      );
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
              rows.map(_mapFoodRowShallow).toList(),
              trimmed,
              frequencyMap: freqMap,
            );
            return _attachPortionUnitsBatch(ranked.take(safeLimit).toList());
          }
        } finally {
          ftsStmt.close();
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
      return _attachPortionUnitsBatch(
        stmt.select(args).map(_mapFoodRowShallow).toList(),
      );
    } finally {
      stmt.close();
    }
  }
}
