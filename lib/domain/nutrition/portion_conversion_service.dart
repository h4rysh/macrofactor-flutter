import 'package:sique/domain/models/food_models.dart';

/// Pure domain helper for Indian portion unit resolution and cooked-vs-raw
/// grain/lentil nutrition conversion.
class PortionConversionService {
  const PortionConversionService._();

  static const double rawGrainCalorieMultiplier = 2.5;

  /// Returns true when [food] represents a cooked grain or lentil entry
  /// (< 220 kcal/100g) eligible for the 2.5x dry/raw weight toggle.
  static bool isEligibleForRawGrainToggle(FoodItem food) {
    if (food.caloriesPer100g >= 220) return false;
    final name = food.name.toLowerCase();
    if (name.startsWith('raw ') ||
        name.contains(' raw') ||
        name.startsWith('dry ') ||
        name.contains(' dry') ||
        name.contains('halwa') ||
        name.contains('vada') ||
        name.contains('poli') ||
        name.contains('khichdi')) {
      return false;
    }
    return name.contains('rice') ||
        name.contains('dal') ||
        name.contains('lentil') ||
        name.contains('chana') ||
        name.contains('rajma') ||
        name.contains('beans') ||
        name.contains('oats');
  }

  /// Returns a [FoodItem] scaled for raw weight when [isRaw] is true and
  /// [food] is eligible, otherwise returns [food] unchanged.
  static FoodItem applyRawConversion(FoodItem food, {required bool isRaw}) {
    if (!(isEligibleForRawGrainToggle(food) && isRaw)) return food;
    return FoodItem(
      id: food.id,
      uuid: food.uuid,
      name: '${food.name} (Raw)',
      category: food.category,
      region: food.region,
      caloriesPer100g: food.caloriesPer100g * rawGrainCalorieMultiplier,
      proteinPer100g: food.proteinPer100g * rawGrainCalorieMultiplier,
      carbsPer100g: food.carbsPer100g * rawGrainCalorieMultiplier,
      fatPer100g: food.fatPer100g * rawGrainCalorieMultiplier,
      fiberPer100g: food.fiberPer100g * rawGrainCalorieMultiplier,
      iconSvg: food.iconSvg,
      source: food.source,
      aliases: food.aliases,
      portionUnits: food.portionUnits,
    );
  }

  /// Calculates nutrition for [food] with optional 2.5x raw grain adjustment.
  static NutritionalValues calculateAdjustedNutrition({
    required FoodItem food,
    required PortionUnit unit,
    required double quantity,
    required OilModifier oilModifier,
    required bool isRaw,
  }) {
    final base = food.calculateNutrition(
      quantity: quantity,
      unit: unit,
      oilModifier: oilModifier,
    );
    if (isEligibleForRawGrainToggle(food) && isRaw) {
      return NutritionalValues(
        calories: base.calories * rawGrainCalorieMultiplier,
        protein: base.protein * rawGrainCalorieMultiplier,
        carbs: base.carbs * rawGrainCalorieMultiplier,
        fat: base.fat * rawGrainCalorieMultiplier,
        fiber: base.fiber * rawGrainCalorieMultiplier,
        totalGrams: base.totalGrams,
      );
    }
    return base;
  }

  /// Augments [portionUnits] with standard Indian fallback units (Grams,
  /// Katori, Ladle, and Roti Piece when applicable).
  static List<PortionUnit> buildEffectiveUnits(
    FoodItem food,
    List<PortionUnit> portionUnits,
  ) {
    final list = List<PortionUnit>.from(portionUnits);
    if (list.isEmpty) {
      list.add(food.defaultPortionUnit);
    }
    if (!list.any((u) => u.unitName.toLowerCase().contains('gram'))) {
      list.add(PortionUnit(
        id: 0,
        foodId: food.id,
        unitName: 'Grams',
        gramWeight: 1.0,
      ));
    }
    if (!list.any((u) => u.unitName.toLowerCase().contains('katori'))) {
      list.add(PortionUnit(
        id: 0,
        foodId: food.id,
        unitName: 'Katori',
        gramWeight: 150.0,
      ));
    }
    if (!list.any((u) => u.unitName.toLowerCase().contains('ladle'))) {
      list.add(PortionUnit(
        id: 0,
        foodId: food.id,
        unitName: 'Ladle',
        gramWeight: 60.0,
      ));
    }
    final nameLower = food.name.toLowerCase();
    if (nameLower.contains('roti') ||
        nameLower.contains('chapati') ||
        nameLower.contains('phulka') ||
        nameLower.contains('paratha')) {
      if (!list.any((u) =>
          u.unitName.toLowerCase().contains('roti') ||
          u.unitName.toLowerCase().contains('piece'))) {
        list.add(PortionUnit(
          id: 0,
          foodId: food.id,
          unitName: 'Roti (Piece)',
          gramWeight: 35.0,
        ));
      }
    }
    return list;
  }

  /// Resolves the initial [PortionUnit] from explicit [initialUnit] or user
  /// [defaultPortionPreference].
  static PortionUnit resolveInitialUnit({
    required List<PortionUnit> effectiveUnits,
    PortionUnit? initialUnit,
    String? defaultPortionPreference,
  }) {
    if (initialUnit != null) {
      final match = effectiveUnits.where(
        (u) => u.unitName.toLowerCase() == initialUnit.unitName.toLowerCase(),
      );
      if (match.isNotEmpty) return match.first;
      return initialUnit;
    }
    final pref = defaultPortionPreference?.toLowerCase() ?? '';
    if (pref.contains('katori')) {
      return effectiveUnits.firstWhere(
        (u) => u.unitName.toLowerCase().contains('katori'),
        orElse: () => effectiveUnits.first,
      );
    }
    if (pref.contains('gram')) {
      return effectiveUnits.firstWhere(
        (u) => u.unitName.toLowerCase().contains('gram'),
        orElse: () => effectiveUnits.first,
      );
    }
    if (pref.contains('roti') || pref.contains('piece')) {
      return effectiveUnits.firstWhere(
        (u) {
          final n = u.unitName.toLowerCase();
          return n.contains('roti') ||
              n.contains('piece') ||
              n.contains('idli');
        },
        orElse: () => effectiveUnits.first,
      );
    }
    return effectiveUnits.first;
  }
}
