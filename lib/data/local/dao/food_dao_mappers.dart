import 'dart:developer' as developer;

import 'package:sique/domain/models/food_models.dart';
import 'package:sqlite3/common.dart';

/// Row-to-model mappers for `FoodDao`.
class FoodDaoMappers {
  const FoodDaoMappers._();

  static FoodItem mapFoodRow(
    Row row, {
    required List<PortionUnit> Function(int foodId) loadPortionUnits,
  }) {
    final foodId = row['id'] as int;
    final portionUnits = loadPortionUnits(foodId);

    int? rawVerified;
    try {
      rawVerified = row['is_verified'] as int?;
    } catch (e, st) {
      developer.log(
        'is_verified column query note',
        name: 'FoodDao',
        error: e,
        stackTrace: st,
      );
    }
    final sourceStr = row['source'] as String? ?? 'ICMR-NIN IFCT 2017';
    final isVerified = rawVerified != null
        ? rawVerified == 1
        : sourceStr != 'Recipe Estimate';

    return FoodItem(
      id: foodId,
      uuid: row['uuid'] as String,
      name: row['name'] as String,
      category: row['category'] as String,
      region: row['region'] as String,
      caloriesPer100g: (row['calories'] as num).toDouble(),
      proteinPer100g: (row['protein'] as num).toDouble(),
      carbsPer100g: (row['carbs'] as num).toDouble(),
      fatPer100g: (row['fat'] as num).toDouble(),
      fiberPer100g: (row['fiber'] as num).toDouble(),
      iconSvg: row['icon_svg'] as String,
      source: sourceStr,
      aliases: row['aliases'] as String? ?? '',
      portionUnits: portionUnits,
      isVerified: isVerified,
      dietTags: row['diet_tags'] as String?,
      allergenTags: row['allergen_tags'] as String?,
      tagsVerified: (row['tags_verified'] as num?)?.toInt() ?? 0,
      isSingleIngredient: (row['is_single_ingredient'] as num?)?.toInt() ?? 0,
    );
  }

  static FoodLogEntry mapFoodLogEntryRow(Row row) {
    final rawSyncUuid = row.containsKey('sync_uuid') ? row['sync_uuid'] : null;
    final rawUpdatedAt = row.containsKey('updated_at')
        ? row['updated_at']
        : null;
    return FoodLogEntry(
      id: row['id'] as int,
      date: row['date'] as String,
      mealType: MealType.values.firstWhere(
        (m) => m.name == row['meal_type'],
        orElse: () => MealType.lunch,
      ),
      foodId: row['food_id'] as int,
      foodName: row['food_name'] as String,
      servingQuantity: (row['serving_quantity'] as num).toDouble(),
      unitName: row['unit_name'] as String,
      gramWeight: (row['gram_weight'] as num).toDouble(),
      calories: (row['calories'] as num).toDouble(),
      protein: (row['protein'] as num).toDouble(),
      carbs: (row['carbs'] as num).toDouble(),
      fat: (row['fat'] as num).toDouble(),
      fiber: (row['fiber'] as num).toDouble(),
      oilModifier: OilModifier.values.firstWhere(
        (o) => o.name == row['oil_modifier'],
        orElse: () => OilModifier.standard,
      ),
      loggedAt:
          DateTime.tryParse(row['logged_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      iconSvg: row['icon_svg'] as String,
      syncUuid: rawSyncUuid is String && rawSyncUuid.isNotEmpty
          ? rawSyncUuid
          : null,
      updatedAt: rawUpdatedAt != null
          ? DateTime.tryParse(rawUpdatedAt.toString())
          : null,
    );
  }
}
