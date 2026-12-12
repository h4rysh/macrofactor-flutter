import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';

/// Manages day completion status and exposes toggle / set / override capabilities.
class DayCompletionsNotifier extends StateNotifier<Map<String, bool>> {
  DayCompletionsNotifier(this._db, [this._ref]) : super({}) {
    refresh();
  }

  final AppDatabase _db;
  final Ref? _ref;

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
    _ref?.read(expenditureSyncServiceProvider).syncCurrent();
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
    StateNotifierProvider<DayCompletionsNotifier, Map<String, bool>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return DayCompletionsNotifier(db, ref);
});

/// Notifier managing daily logged meals.
class DailyFoodLogsNotifier extends StateNotifier<List<FoodLogEntry>> {
  DailyFoodLogsNotifier(this._db, this._date, [this._ref]) : super([]) {
    refresh();
  }

  final AppDatabase _db;
  final String _date;
  final Ref? _ref;

  void _notifyMutation() {
    if (_ref != null) {
      _ref.read(foodLogsRevisionProvider.notifier).state++;
      _ref.read(expenditureSyncServiceProvider).syncCurrent();
    }
  }

  void refresh() {
    state = _db.getFoodLogsForDate(_date);
  }

  int addFood(FoodLogEntry entry) {
    final id = _db.insertFoodLog(entry);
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

  int restoreEntry(FoodLogEntry entry) {
    final id = _db.restoreFoodLog(entry);
    refresh();
    _notifyMutation();
    return id;
  }

  /// Copies all food entries from [fromDate] ('yyyy-MM-dd') into the current date.
  /// Returns the number of copied entries.
  int copyFromDate(String fromDate) {
    final sourceLogs = _db.getFoodLogsForDate(fromDate);
    if (sourceLogs.isEmpty) return 0;

    final targetParts = _date.split('-');
    if (targetParts.length != 3) return 0;
    final targetYear = int.tryParse(targetParts[0]);
    final targetMonth = int.tryParse(targetParts[1]);
    final targetDay = int.tryParse(targetParts[2]);
    if (targetYear == null || targetMonth == null || targetDay == null) {
      return 0;
    }
    final checkDate = DateTime(targetYear, targetMonth, targetDay);
    if (checkDate.year != targetYear ||
        checkDate.month != targetMonth ||
        checkDate.day != targetDay) {
      return 0;
    }

    _db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      for (final src in sourceLogs) {
        final newLoggedAt = DateTime(
          targetYear,
          targetMonth,
          targetDay,
          src.loggedAt.hour,
          src.loggedAt.minute,
          src.loggedAt.second,
        );
        final newEntry = src.copyWith(
          id: 0,
          date: _date,
          loggedAt: newLoggedAt,
        );
        _db.insertFoodLog(newEntry);
      }
      _db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        _db.rawDb.execute('ROLLBACK;');
      } catch (_) {}
      rethrow;
    }
    refresh();
    _notifyMutation();
    return sourceLogs.length;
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
    if (entries.isEmpty) return;
    _db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      for (final entry in entries) {
        _db.insertFoodLog(entry);
      }
      _db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        _db.rawDb.execute('ROLLBACK;');
      } catch (_) {}
      rethrow;
    }
    refresh();
    _notifyMutation();
  }
}

final dailyFoodLogsProvider =
    StateNotifierProvider<DailyFoodLogsNotifier, List<FoodLogEntry>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  final date = ref.watch(selectedDateProvider);
  return DailyFoodLogsNotifier(db, date, ref);
});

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

  final result = db.getRecentFoods(limit: 10);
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

/// Aggregated micronutrient intake vs RDA for the active selected date.
final dailyMicronutrientsProvider =
    Provider<List<DailyMicronutrientIntake>>((ref) {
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
