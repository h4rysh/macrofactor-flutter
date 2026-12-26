import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_providers.dart';
import 'package:sique/presentation/providers/notification_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';

/// Window during which a newly logged food entry shows its arrival highlight.
const Duration kFreshLogArrivalWindow = Duration(seconds: 6);

/// Prunes entries older than [kFreshLogArrivalWindow] and records every
/// positive ID in [ids] at [now], returning an unmodifiable map.
Map<int, DateTime> pruneAndRecordLoggedIds(
  Map<int, DateTime> current,
  Iterable<int> ids,
  DateTime now,
) {
  final next = <int, DateTime>{};
  for (final entry in current.entries) {
    if (now.difference(entry.value) <= kFreshLogArrivalWindow) {
      next[entry.key] = entry.value;
    }
  }
  for (final id in ids) {
    if (id > 0) {
      next[id] = now;
    }
  }
  return Map<int, DateTime>.unmodifiable(next);
}

class LastLoggedEntryIdsNotifier extends Notifier<Map<int, DateTime>> {
  @override
  Map<int, DateTime> build() {
    ref.watch(userDataEpochProvider);
    return const {};
  }

  void set(Map<int, DateTime> value) => state = value;
}

/// Tracks recently logged entry IDs with their arrival timestamp for the
/// one-shot timeline arrival highlight impulse.
final lastLoggedEntryIdsProvider =
    NotifierProvider<LastLoggedEntryIdsNotifier, Map<int, DateTime>>(
      LastLoggedEntryIdsNotifier.new,
    );

/// Records newly logged entry [ids] into [lastLoggedEntryIdsProvider] after
/// pruning expired timestamps using [clockProvider].
void recordLoggedEntryIds(Ref ref, Iterable<int> ids) {
  final now = ref.read(clockProvider)();
  final notifier = ref.read(lastLoggedEntryIdsProvider.notifier);
  notifier.set(
    pruneAndRecordLoggedIds(ref.read(lastLoggedEntryIdsProvider), ids, now),
  );
}

/// Manages day completion status and exposes toggle / set / override capabilities.
class DayCompletionsNotifier extends Notifier<Map<String, bool>> {
  late AppDatabase _db;

  @override
  Map<String, bool> build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    return _db.getDayCompletions();
  }

  void refresh() {
    state = _db.getDayCompletions();
  }

  void toggleDayComplete(String date) {
    final current = isDayComplete(date);
    setDayComplete(date, !current);
  }

  void setDayComplete(String date, bool isComplete) {
    _db.setDayComplete(date, isComplete);
    state = {...state, date: isComplete};
    ref.read(expenditureSyncServiceProvider).syncCurrent();
    ref.read(cloudSyncStateProvider.notifier).syncDailyBucket(date);
    ref.read(notificationReconcilerProvider)();
  }

  /// Persists `day_completions[dateStr] = true` (1) for the active tenant,
  /// triggering reactive Kalman expenditure + excluded-day driver summary
  /// recomputation via `dayCompletionsProvider` watchers.
  void overrideExcludedDayComplete(String dateStr) {
    setDayComplete(dateStr, true);
  }

  bool isDayComplete(String date) {
    if (state.containsKey(date)) return state[date]!;
    return _db.isDayComplete(date);
  }
}

final dayCompletionsProvider =
    NotifierProvider<DayCompletionsNotifier, Map<String, bool>>(
      DayCompletionsNotifier.new,
    );

/// Notifier managing daily logged meals.
class DailyFoodLogsNotifier extends Notifier<List<FoodLogEntry>> {
  late AppDatabase _db;
  late String _date;

  @override
  List<FoodLogEntry> build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    _date = ref.watch(selectedDateProvider);
    return _db.getFoodLogsForDate(_date);
  }

  void _notifyMutation() {
    if (!ref.mounted) return;
    ref.read(foodLogsRevisionProvider.notifier).bump();
    ref.read(expenditureSyncServiceProvider).syncCurrent();
    ref.read(cloudSyncStateProvider.notifier).syncDailyBucket(_date);
    ref.read(notificationReconcilerProvider)();
  }

  void refresh() {
    if (!ref.mounted) return;
    state = _db.getFoodLogsForDate(_date);
  }

  int addFood(FoodLogEntry entry) {
    final id = _db.insertFoodLog(entry);
    if (ref.mounted) {
      recordLoggedEntryIds(ref, [id]);
    }
    refresh();
    _notifyMutation();
    return id;
  }

  void deleteFood(int id) {
    _db.deleteFoodLog(id);
    refresh();
    _notifyMutation();
  }

  void removeEntry(int? id) {
    if (id != null) {
      deleteFood(id);
    }
  }

  /// Removes multiple food log entries by ID in one refresh/sync cycle.
  void removeEntries(List<int> ids) {
    if (ids.isEmpty) return;
    for (final id in ids) {
      _db.deleteFoodLog(id);
    }
    refresh();
    _notifyMutation();
  }

  int restoreEntry(FoodLogEntry entry) {
    final id = _db.restoreFoodLog(entry);
    refresh();
    _notifyMutation();
    return id;
  }

  /// Copies all food entries from [fromDate] ('yyyy-MM-dd') into the current date.
  /// Returns the number of copied entries.
  int copyFromDate(String fromDate) {
    return copyFromDateReturningIds(fromDate).length;
  }

  /// Copies all food entries from [fromDate] ('yyyy-MM-dd') into the current date.
  /// Returns the newly inserted entry IDs (for Undo support).
  List<int> copyFromDateReturningIds(String fromDate) {
    final sourceLogs = _db.getFoodLogsForDate(fromDate);
    if (sourceLogs.isEmpty) return const [];

    final targetParts = _date.split('-');
    if (targetParts.length != 3) return const [];
    final targetYear = int.tryParse(targetParts[0]);
    final targetMonth = int.tryParse(targetParts[1]);
    final targetDay = int.tryParse(targetParts[2]);
    if (targetYear == null || targetMonth == null || targetDay == null) {
      return const [];
    }
    final checkDate = DateTime(targetYear, targetMonth, targetDay);
    if (checkDate.year != targetYear ||
        checkDate.month != targetMonth ||
        checkDate.day != targetDay) {
      return const [];
    }

    final entriesToCopy = <FoodLogEntry>[
      for (final src in sourceLogs)
        FoodLogEntry(
          id: 0,
          date: _date,
          mealType: src.mealType,
          foodId: src.foodId,
          foodName: src.foodName,
          servingQuantity: src.servingQuantity,
          unitName: src.unitName,
          gramWeight: src.gramWeight,
          calories: src.calories,
          protein: src.protein,
          carbs: src.carbs,
          fat: src.fat,
          fiber: src.fiber,
          oilModifier: src.oilModifier,
          loggedAt: DateTime(
            targetYear,
            targetMonth,
            targetDay,
            src.loggedAt.hour,
            src.loggedAt.minute,
            src.loggedAt.second,
          ),
          iconSvg: src.iconSvg,
        ),
    ];
    final insertedIds = _db.foodDao.insertFoodLogsBatch(entriesToCopy);
    if (ref.mounted) {
      recordLoggedEntryIds(ref, insertedIds);
    }
    refresh();
    _notifyMutation();
    return insertedIds;
  }

  /// Inserts [entries] atomically inside a single SQLite transaction and emits
  /// one state refresh + mutation notification (used by batch Copy Yesterday).
  List<int> addEntriesBatch(List<FoodLogEntry> entries) {
    if (entries.isEmpty) return const [];
    final insertedIds = _db.foodDao.insertFoodLogsBatch(entries);
    if (ref.mounted) {
      recordLoggedEntryIds(ref, insertedIds);
    }
    refresh();
    _notifyMutation();
    return insertedIds;
  }

  int addEntry({
    required FoodItem food,
    required PortionUnit portionUnit,
    required double quantity,
    required MealType mealType,
    required OilModifier oilModifier,
    required DateTime loggedAt,
    double? oilGrams,
  }) {
    final nutrition = food.calculateNutrition(
      quantity: quantity,
      unit: portionUnit,
      oilModifier: oilModifier,
      oilGrams: oilGrams,
    );

    final entry = FoodLogEntry(
      id: 0,
      date: DateFormat('yyyy-MM-dd').format(loggedAt),
      mealType: mealType,
      foodId: food.id,
      foodName: food.name,
      servingQuantity: quantity,
      unitName: portionUnit.unitName,
      gramWeight: nutrition.totalGrams,
      calories: nutrition.calories,
      protein: nutrition.protein,
      carbs: nutrition.carbs,
      fat: nutrition.fat,
      fiber: nutrition.fiber,
      oilModifier: oilModifier,
      loggedAt: loggedAt,
      iconSvg: food.iconSvg,
    );
    return addFood(entry);
  }

  /// Atomically updates an existing food log entry in-place without delete+insert.
  void updateEntry({
    required int id,
    required FoodItem food,
    required PortionUnit portionUnit,
    required double quantity,
    required MealType mealType,
    required OilModifier oilModifier,
    required DateTime loggedAt,
    double? oilGrams,
  }) {
    final nutrition = food.calculateNutrition(
      quantity: quantity,
      unit: portionUnit,
      oilModifier: oilModifier,
      oilGrams: oilGrams,
    );

    final updated = FoodLogEntry(
      id: id,
      date: DateFormat('yyyy-MM-dd').format(loggedAt),
      mealType: mealType,
      foodId: food.id,
      foodName: food.name,
      servingQuantity: quantity,
      unitName: portionUnit.unitName,
      gramWeight: nutrition.totalGrams,
      calories: nutrition.calories,
      protein: nutrition.protein,
      carbs: nutrition.carbs,
      fat: nutrition.fat,
      fiber: nutrition.fiber,
      oilModifier: oilModifier,
      loggedAt: loggedAt,
      iconSvg: food.iconSvg,
    );
    _db.updateFoodLog(updated);
    refresh();
    _notifyMutation();
  }

  /// Batch-inserts multiple pre-built entries atomically so downstream Kalman
  /// and challenge providers recompute once instead of N times.
  void addEntries(List<FoodLogEntry> entries) {
    addEntriesBatch(entries);
  }
}

final dailyFoodLogsProvider =
    NotifierProvider<DailyFoodLogsNotifier, List<FoodLogEntry>>(
      DailyFoodLogsNotifier.new,
    );

/// Aggregate total calories and macronutrients consumed for selected date.
final dailyNutritionSummaryProvider = Provider<NutritionalValues>((ref) {
  final logs = ref.watch(dailyFoodLogsProvider);

  double totalCalories = 0.0;
  double totalProtein = 0.0;
  double totalCarbs = 0.0;
  double totalFat = 0.0;
  double totalFiber = 0.0;
  double totalGrams = 0.0;

  for (final entry in logs) {
    totalCalories += entry.effectiveCalories;
    totalProtein += entry.effectiveProtein;
    totalCarbs += entry.effectiveCarbs;
    totalFat += entry.effectiveFat;
    totalFiber += entry.effectiveFiber;
    totalGrams += entry.gramWeight < 0 ? 0.0 : entry.gramWeight;
  }

  return NutritionalValues(
    calories: totalCalories,
    protein: totalProtein,
    carbs: totalCarbs,
    fat: totalFat,
    fiber: totalFiber,
    totalGrams: totalGrams,
  );
});

/// Recently and frequently logged foods for 1-tap quick logging / search suggestions.
final recentLoggedFoodsProvider = Provider<List<FoodItem>>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  final db = ref.watch(databaseProvider);

  final result = List<FoodItem>.of(db.getRecentFoods(limit: 10));
  final seenIds = result.map((f) => f.id).toSet();

  // Fallback to top catalog staples if fewer than 5 items have been logged
  if (result.length < 5) {
    final defaults = db.searchFoods('', limit: 8);
    for (final food in defaults) {
      if (seenIds.add(food.id)) {
        result.add(food);
      }
      if (result.length >= 8) break;
    }
  }

  return result;
});

/// Pre-cached default food catalog browse list for FoodSearchScreen's
/// frame-0 render so opening FoodSearchScreen never flashes a spinner
/// or spawns a worker isolate mid-transition.
final defaultFoodBrowseProvider = Provider<List<FoodItem>>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.foodDao.searchFoodsFiltered('', filterKey: 'all', limit: 60);
});

/// Aggregated micronutrient intake vs RDA for the active selected date.
final dailyMicronutrientsProvider = Provider<List<DailyMicronutrientIntake>>((
  ref,
) {
  ref.watch(dailyFoodLogsProvider);
  ref.watch(foodLogsRevisionProvider);
  final dateStr = ref.watch(selectedDateProvider);
  final profile = ref.watch(userProfileProvider);
  final db = ref.watch(databaseProvider);
  final parsedDate = DateTime.tryParse(dateStr) ?? ref.read(clockProvider)();
  return db.barcodeDao.getDailyMicronutrientIntake(
    parsedDate,
    userId: db.currentUserId,
    isFemale: !profile.isMale,
  );
});
