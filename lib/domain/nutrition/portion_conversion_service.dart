import 'package:sique/domain/models/food_models.dart';

/// Pure domain helper for Indian portion unit resolution and cooked-vs-raw
/// grain/lentil nutrition conversion.
class PortionConversionService {
  const PortionConversionService._();

  static const double rawGrainCalorieMultiplier = 2.5;

  /// Default setting value that respects each food's natural database unit
  /// (e.g., `1 Roti` for chapati, `1 Medium Banana` for banana, `1 Katori` for dal).
  static const String defaultPortionSettingSmart = 'Smart (Food Default)';

  static const List<String> _nonRawCompositeTokens = [
    'raw ',
    ' raw',
    'dry ',
    ' dry',
    'halwa',
    'vada',
    'poli',
    'khichdi',
    'curd rice',
    'fried rice',
    'biryani',
    'pulao',
    'pulav',
    'upma',
    'masala',
    'makhani',
    'tadka',
    'green beans',
    'french beans',
    'runner beans',
    'salad',
    'soup',
    'curry',
    'gravy',
    'idli',
    'dosa',
    'chilla',
    'cheela',
    'tikki',
    'pakora',
    'chaat',
    'kheer',
    'payasam',
    'pongal',
    'bisibele',
    'bisi bele',
    'sambar',
  ];

  static const List<String> _scoopableTokens = [
    'dal',
    'dhal',
    'lentil',
    'curry',
    'sabzi',
    'sabji',
    'gravy',
    'masala',
    'rice',
    'khichdi',
    'pulao',
    'biryani',
    'curd',
    'dahi',
    'yogurt',
    'yoghurt',
    'raita',
    'soup',
    'stew',
    'porridge',
    'oats',
    'halwa',
    'kheer',
    'payasam',
    'sambar',
    'rasam',
    'chutney',
    'pongal',
    'upma',
    'poha',
    'bhurji',
    'chole',
    'chana',
    'rajma',
    'kadhi',
    'palak',
    'matar',
    'paneer',
    'korma',
    'kadai',
    'makhani',
    'sauce',
    'milk',
    'lassi',
    'shake',
    'smoothie',
    'pudding',
  ];

  static const List<String> _nonScoopableTokens = [
    'roti',
    'chapati',
    'phulka',
    'paratha',
    'naan',
    'kulcha',
    'dosa',
    'idli',
    'vada',
    'samosa',
    'puri',
    'poori',
    'bhatura',
    'bhakri',
    'thepla',
    'bread',
    'toast',
    'bun',
    'pav',
    'biscuit',
    'cookie',
    'egg',
    'banana',
    'apple',
    'mango',
    'orange',
    'pineapple',
    'oil',
    'ghee',
    'butter',
    'roll',
    'wrap',
    'sandwich',
    'burger',
    'gulab jamun',
    'rasgulla',
    'laddoo',
    'laddu',
    'barfi',
  ];

  static bool _isScoopableOrLiquid(FoodItem food) {
    final hay = '${food.name} ${food.category}'.toLowerCase();
    for (final tok in _nonScoopableTokens) {
      if (hay.contains(tok)) return false;
    }
    for (final tok in _scoopableTokens) {
      if (hay.contains(tok)) return true;
    }
    return false;
  }

  static const List<String> _nonOilCategories = [
    'beverage',
    'cafe',
    'fruit',
    'nut',
    'seed',
    'sports nutrition',
    'supplement',
    'fats & oils',
    'dairy & raita',
    'dip',
    'spread',
    'condiment',
    'chutney',
    'sweets & desserts',
  ];

  /// Word-boundary matcher so short tokens like `tea`, `gin`, or `rum` never
  /// falsely match cooked dishes like `steamed`, `steak`, `ginger`, or
  /// `drumstick`.
  static final RegExp _nonOilNamePattern = RegExp(
    r'\b('
    r'coffee|kaapi|tea|chai|latte|cappuccino|espresso|americano|mocha|'
    r'cold brew|juice|smoothie|shake|cooler|lassi|buttermilk|chaas|milk|soda|'
    r'cola|water|coconut water|sugarcane|sharbat|shikanji|jaljeera|thandai|'
    r'sattu drink|squash|lemonade|nimbu pani|energy drink|ors|'
    r'electrolyte|kombucha|beer|wine|whisky|whiskey|vodka|rum|gin|'
    r'cocktail|hot chocolate|whey|casein|creatine|bcaa|protein powder|'
    r'protein bar|mass gainer|pre-workout|banana|apple|mango|orange|'
    r'grapes?|watermelon|papaya|guava|pomegranate|pineapple|strawberr(?:y|ies)|'
    r'blueberr(?:y|ies)|kiwi|pear|peach|plum|avocado|dates|raisins?|'
    r'almonds?|walnuts?|cashews?|pistachios?|peanut butter|almond butter|'
    r'chia seeds?|flax seeds?|pumpkin seeds?|sunflower seeds?|honey|'
    r'jaggery|sugar|olive oil|coconut oil|mustard oil|sunflower oil|'
    r'groundnut oil|ghee|butter|curd|dahi|yogurt|yoghurt|ice cream|'
    r'kulfi|falooda|kheer|rasmalai|gulab jamun|rasgulla|barfi|ladd?oo|'
    r'jalebi|chocolate|candy|biscuits?|cookies?'
    r')\b',
    caseSensitive: false,
  );

  /// Matches deep-fried dishes where selecting the `0 Oil` / `None (0 kcal)`
  /// modifier models air-frying / zero-added-oil preparation (excluding dishes
  /// that are already steamed, air-fried, baked, grilled, boiled, or tandoori).
  static final RegExp _deepFriedPattern = RegExp(
    r'\b('
    r'chicken\s*65|gobi\s*65|paneer\s*65|fish\s*65|fried\s+momos?|'
    r'samosa|pakora|pakoda|bhajji|bhajiya|bonda|medu\s+vada|vada|'
    r'puri|poori|bhatura|french\s+fries|kachori|manchurian|spring\s+roll|'
    r'deep[\s-]*fried|fried\s+chicken|crispy\s+chicken|crispy\s+corn'
    r')\b',
    caseSensitive: false,
  );

  static final RegExp _nonFriedExcludePattern = RegExp(
    r'\b(air[\s-]*fried|steamed|tandoori|grilled|baked|boiled|kadhi\s+pakora)\b',
    caseSensitive: false,
  );

  /// Per-100g oil subtraction applied when `OilModifier.standard` (`0 Oil`) is
  /// selected on a deep-fried dish to represent air-frying / zero added oil.
  static const double deepFriedZeroOilKcalPer100g = 80.0;
  static const double deepFriedZeroOilFatPer100g = 8.9;

  /// Returns true when [food] is a deep-fried dish whose base DB calories
  /// include frying oil (making `0 Oil` represent air-fried preparation).
  static bool isDeepFriedDish(FoodItem food) {
    final name = food.name;
    if (_nonFriedExcludePattern.hasMatch(name)) return false;
    return _deepFriedPattern.hasMatch(name);
  }

  /// Returns true when [food] is a cooked dish where an added cooking oil /
  /// ghee modifier makes culinary sense. Excludes beverages, whole fruits,
  /// supplements, nuts/seeds, pure fats/oils, dairy/curd, dips, and snacks.
  static bool isEligibleForOilModifier(FoodItem food) {
    if (isDeepFriedDish(food)) return true;
    final cat = food.category.toLowerCase();
    for (final excluded in _nonOilCategories) {
      if (cat.contains(excluded)) return false;
    }
    return !_nonOilNamePattern.hasMatch(food.name);
  }

  /// Returns true when [food] represents a plain cooked grain or lentil entry
  /// (< 220 kcal/100g) eligible for the 2.5x dry/raw weight toggle.
  static bool isEligibleForRawGrainToggle(FoodItem food) {
    if (food.caloriesPer100g >= 220) return false;
    final name = food.name.toLowerCase();
    for (final excluded in _nonRawCompositeTokens) {
      if (name.contains(excluded)) return false;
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
  ///
  /// Any [oilModifier] delta is applied *after* raw-grain scaling so added
  /// cooking oil is never multiplied by 2.5x.
  static NutritionalValues calculateAdjustedNutrition({
    required FoodItem food,
    required PortionUnit unit,
    required double quantity,
    required OilModifier oilModifier,
    required bool isRaw,
    bool applyZeroOilAirFry = false,
  }) {
    if (isEligibleForRawGrainToggle(food) && isRaw) {
      final baseNoOil = food.calculateNutrition(
        quantity: quantity,
        unit: unit,
        oilModifier: OilModifier.standard,
      );
      final withOil = food.calculateNutrition(
        quantity: quantity,
        unit: unit,
        oilModifier: oilModifier,
      );
      final oilDeltaKcal = withOil.calories - baseNoOil.calories;
      final oilDeltaFat = withOil.fat - baseNoOil.fat;
      return NutritionalValues(
        calories:
            (baseNoOil.calories * rawGrainCalorieMultiplier) + oilDeltaKcal,
        protein: baseNoOil.protein * rawGrainCalorieMultiplier,
        carbs: baseNoOil.carbs * rawGrainCalorieMultiplier,
        fat: (baseNoOil.fat * rawGrainCalorieMultiplier) + oilDeltaFat,
        fiber: baseNoOil.fiber * rawGrainCalorieMultiplier,
        totalGrams: baseNoOil.totalGrams,
      );
    }
    return food.calculateNutrition(
      quantity: quantity,
      unit: unit,
      oilModifier: oilModifier,
      applyZeroOilAirFry: applyZeroOilAirFry,
    );
  }

  /// Augments [portionUnits] with Grams and category-appropriate Indian
  /// fallback units (Katori/Ladle only for scoopable/liquid dishes, and
  /// Roti Piece for flatbreads).
  static List<PortionUnit> buildEffectiveUnits(
    FoodItem food,
    List<PortionUnit> portionUnits,
  ) {
    final list = List<PortionUnit>.from(portionUnits);
    if (list.isEmpty) {
      list.add(food.defaultPortionUnit);
    }
    if (!list.any((u) => u.unitName.toLowerCase().contains('gram'))) {
      list.add(
        PortionUnit(id: 0, foodId: food.id, unitName: 'Grams', gramWeight: 1.0),
      );
    }
    if (_isScoopableOrLiquid(food)) {
      if (!list.any((u) => u.unitName.toLowerCase().contains('katori'))) {
        list.add(
          PortionUnit(
            id: 0,
            foodId: food.id,
            unitName: 'Katori',
            gramWeight: 150.0,
          ),
        );
      }
      if (!list.any((u) => u.unitName.toLowerCase().contains('ladle'))) {
        list.add(
          PortionUnit(
            id: 0,
            foodId: food.id,
            unitName: 'Ladle',
            gramWeight: 60.0,
          ),
        );
      }
    }
    final nameLower = food.name.toLowerCase();
    if (nameLower.contains('roti') ||
        nameLower.contains('chapati') ||
        nameLower.contains('phulka') ||
        nameLower.contains('paratha')) {
      if (!list.any(
        (u) =>
            u.unitName.toLowerCase().contains('roti') ||
            u.unitName.toLowerCase().contains('piece'),
      )) {
        list.add(
          PortionUnit(
            id: 0,
            foodId: food.id,
            unitName: 'Roti (Piece)',
            gramWeight: 35.0,
          ),
        );
      }
    }
    return list;
  }

  /// Resolves the initial [PortionUnit] from explicit [initialUnit] or user
  /// [defaultPortionPreference].
  ///
  /// When [defaultPortionPreference] is `'Smart (Food Default)'` or unset,
  /// respects the food's own `isDefault` database unit first.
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
    final naturalDefault = effectiveUnits.firstWhere(
      (u) => u.isDefault,
      orElse: () => effectiveUnits.first,
    );
    final pref = defaultPortionPreference?.toLowerCase() ?? '';
    if (pref.isEmpty || pref.contains('smart') || pref.contains('default')) {
      return naturalDefault;
    }
    if (pref.contains('katori')) {
      return effectiveUnits.firstWhere(
        (u) => u.unitName.toLowerCase().contains('katori'),
        orElse: () => naturalDefault,
      );
    }
    if (pref.contains('gram')) {
      return effectiveUnits.firstWhere(
        (u) => u.unitName.toLowerCase().contains('gram'),
        orElse: () => naturalDefault,
      );
    }
    if (pref.contains('roti') || pref.contains('piece')) {
      return effectiveUnits.firstWhere((u) {
        final n = u.unitName.toLowerCase();
        return n.contains('roti') ||
            n.contains('piece') ||
            n.contains('idli') ||
            n.contains('dosa');
      }, orElse: () => naturalDefault);
    }
    return naturalDefault;
  }
}
