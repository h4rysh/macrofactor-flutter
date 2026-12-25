part of 'backup_codec.dart';

/// Secondary Wave 4/5/6 record mappers for [BackupCodec].
class _BackupSecondaryMappers {
  const _BackupSecondaryMappers._();

  static BodyMeasurementEntry bodyMeasurementFromMap(Map<String, dynamic> m) =>
      BodyMeasurementEntry(
        id: m['id'] as String,
        userId: m['user_id'] as String? ?? 'default_user',
        date: DateTime.tryParse(m['date']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        waistCm: BackupCodec._clampOptionalFinite(
            m['waist_cm'] as num?, 30.0, 250.0),
        hipsCm:
            BackupCodec._clampOptionalFinite(m['hips_cm'] as num?, 40.0, 250.0),
        chestCm: BackupCodec._clampOptionalFinite(
            m['chest_cm'] as num?, 40.0, 250.0),
        neckCm:
            BackupCodec._clampOptionalFinite(m['neck_cm'] as num?, 20.0, 80.0),
        bicepsCm: BackupCodec._clampOptionalFinite(
            m['biceps_cm'] as num?, 15.0, 100.0),
        thighCm: BackupCodec._clampOptionalFinite(
            m['thigh_cm'] as num?, 25.0, 150.0),
        bodyFatPct: BackupCodec._clampOptionalFinite(
            m['body_fat_pct'] as num?, 2.0, 70.0),
        source: m['source'] as String? ?? 'manual',
        notes: m['notes'] as String?,
        loggedAt: DateTime.tryParse(m['logged_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );

  static Map<String, dynamic> foodToMap(FoodItem f) => {
        'id': f.id,
        'uuid': f.uuid,
        'name': f.name,
        'category': f.category,
        'region': f.region,
        'caloriesPer100g': f.caloriesPer100g,
        'proteinPer100g': f.proteinPer100g,
        'carbsPer100g': f.carbsPer100g,
        'fatPer100g': f.fatPer100g,
        'fiberPer100g': f.fiberPer100g,
        'iconSvg': f.iconSvg,
        'source': f.source,
        'aliases': f.aliases,
        'isVerified': f.isVerified,
        'diet_tags': f.dietTags,
        'allergen_tags': f.allergenTags,
        'tags_verified': f.tagsVerified,
        'is_single_ingredient': f.isSingleIngredient,
      };

  static FoodItem foodFromMap(Map<String, dynamic> m) {
    final rawName = m['name'] as String? ?? 'Custom Food';
    return FoodItem(
      id: (m['id'] as num).toInt(),
      uuid: m['uuid'] as String? ?? 'custom_${m['id']}',
      name: rawName.length > 200 ? rawName.substring(0, 200) : rawName,
      category: m['category'] as String? ?? 'Custom',
      region: m['region'] as String? ?? 'Custom',
      caloriesPer100g:
          BackupCodec._clampFinite(m['caloriesPer100g'] as num?, 0.0, 1000.0),
      proteinPer100g:
          BackupCodec._clampFinite(m['proteinPer100g'] as num?, 0.0, 100.0),
      carbsPer100g:
          BackupCodec._clampFinite(m['carbsPer100g'] as num?, 0.0, 100.0),
      fatPer100g: BackupCodec._clampFinite(m['fatPer100g'] as num?, 0.0, 100.0),
      fiberPer100g:
          BackupCodec._clampFinite(m['fiberPer100g'] as num?, 0.0, 100.0),
      iconSvg: m['iconSvg'] as String? ?? 'i1.svg',
      source: m['source'] as String? ?? 'Custom',
      aliases: m['aliases'] as String? ?? '',
      isVerified: m['isVerified'] as bool? ?? false,
      dietTags: m['diet_tags'] is String ? m['diet_tags'] as String : null,
      allergenTags:
          m['allergen_tags'] is String ? m['allergen_tags'] as String : null,
      tagsVerified: 0,
      isSingleIngredient:
          ((m['is_single_ingredient'] as num?)?.toInt() ?? 0) == 1 ? 1 : 0,
    );
  }

  static WaterLog waterLogFromMap(Map<String, dynamic> m) => WaterLog(
        userId: m['user_id'] as String? ?? 'default_user',
        date: m['date'] as String,
        amountMl: BackupCodec._clampFinite(m['amount_ml'] as num?, 0.0, 20000.0)
            .round(),
        loggedAt: DateTime.tryParse(m['logged_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        syncUuid:
            m['sync_uuid'] is String && (m['sync_uuid'] as String).isNotEmpty
                ? m['sync_uuid'] as String
                : null,
        updatedAt: m['updated_at'] != null
            ? DateTime.tryParse(m['updated_at'].toString())
            : null,
      );

  static Map<String, dynamic> fastingSessionToMap(FastingSession f) => {
        'id': f.id,
        'user_id': f.userId,
        'protocol': f.protocol.name,
        'start_time': f.startTime.toIso8601String(),
        'target_end_time': f.targetEndTime.toIso8601String(),
        'actual_end_time': f.actualEndTime?.toIso8601String(),
        'state': f.state,
        'notes': f.notes,
      };

  static FastingSession fastingSessionFromMap(Map<String, dynamic> m) =>
      FastingSession(
        id: m['id'] as String,
        userId: m['user_id'] as String? ?? 'default_user',
        protocol: FastingProtocol.fromString(m['protocol'] as String),
        startTime: DateTime.tryParse(m['start_time']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        targetEndTime:
            DateTime.tryParse(m['target_end_time']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
        actualEndTime: m['actual_end_time'] != null
            ? DateTime.tryParse(m['actual_end_time'].toString())
            : null,
        state: m['state'] as String? ?? 'completed',
        notes: m['notes'] as String?,
      );

  static Map<String, dynamic> recipeToMap(CustomRecipe r) => {
        'id': r.id,
        'user_id': r.userId,
        'name': r.name,
        'servings': r.safeServings,
        'total_weight_g': r.totalWeightG,
        'cooked_weight_g': r.cookedWeightG,
        'prep_instructions': r.prepInstructions,
        'source_url': r.sourceUrl,
        'created_at': r.createdAt.toIso8601String(),
        'updated_at': r.updatedAt.toIso8601String(),
        'ingredients': r.ingredients
            .map((i) => {
                  'id': i.id,
                  'recipe_id': i.recipeId,
                  'food_id': i.foodId,
                  'food_name': i.foodName,
                  'serving_quantity': i.servingQuantity,
                  'unit_name': i.unitName,
                  'gram_weight': i.gramWeight,
                  'calories': i.calories,
                  'protein': i.protein,
                  'carbs': i.carbs,
                  'fat': i.fat,
                  'fiber': i.fiber,
                })
            .toList(),
      };

  static CustomRecipe recipeFromMap(Map<String, dynamic> m) {
    final rawName = m['name'] as String;
    final rawIngredients = (m['ingredients'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .take(BackupCodec.maxRecipeIngredients);
    return CustomRecipe(
      id: m['id'] as String,
      userId: m['user_id'] as String? ?? 'default_user',
      name: rawName.length > 200 ? rawName.substring(0, 200) : rawName,
      servings: BackupCodec._clampFinite(
        m['servings'] as num?,
        1.0,
        1000.0,
        fallback: 1.0,
      ).round(),
      totalWeightG: BackupCodec._clampOptionalFinite(
          m['total_weight_g'] as num?, 0.1, 100000.0),
      cookedWeightG: BackupCodec._clampOptionalFinite(
          m['cooked_weight_g'] as num?, 0.1, 100000.0),
      prepInstructions: m['prep_instructions'] as String?,
      sourceUrl: BackupCodec._sanitizeHttpUrl(m['source_url']),
      createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.tryParse(m['updated_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      ingredients: rawIngredients
          .map((i) => RecipeIngredient(
                id: i['id'] as String,
                recipeId: i['recipe_id'] as String,
                foodId: (i['food_id'] as num).toInt(),
                foodName: (i['food_name'] as String).length > 200
                    ? (i['food_name'] as String).substring(0, 200)
                    : i['food_name'] as String,
                servingQuantity: BackupCodec._clampFinite(
                  i['serving_quantity'] as num?,
                  0.01,
                  500.0,
                  fallback: 1.0,
                ),
                unitName: i['unit_name'] as String,
                gramWeight: BackupCodec._clampFinite(
                  i['gram_weight'] as num?,
                  0.1,
                  20000.0,
                  fallback: 100.0,
                ),
                calories: BackupCodec._clampFinite(
                    i['calories'] as num?, 0.0, 20000.0),
                protein:
                    BackupCodec._clampFinite(i['protein'] as num?, 0.0, 2000.0),
                carbs:
                    BackupCodec._clampFinite(i['carbs'] as num?, 0.0, 3000.0),
                fat: BackupCodec._clampFinite(i['fat'] as num?, 0.0, 2000.0),
                fiber: BackupCodec._clampFinite(i['fiber'] as num?, 0.0, 500.0),
              ))
          .toList(),
    );
  }

  static Map<String, dynamic> repeatItemToMap(RepeatItemRecord r) => {
        'id': r.id,
        'user_id': r.userId,
        'food_id': r.foodId,
        'food_name': r.foodName,
        'meal_type': r.mealType,
        'hour': r.hour,
        'serving_quantity': r.servingQuantity,
        'unit_name': r.unitName,
        'gram_weight': r.gramWeight,
        'calories': r.calories,
        'protein': r.protein,
        'carbs': r.carbs,
        'fat': r.fat,
        'fiber': r.fiber,
        'active_days_mask': r.activeDaysMask,
        'is_active': r.isActive,
        'last_logged_date': r.lastLoggedDate,
        'created_at': r.createdAt,
      };

  static RepeatItemRecord repeatItemFromMap(Map<String, dynamic> m) =>
      RepeatItemRecord(
        id: m['id'] as String,
        userId: m['user_id'] as String? ?? 'default_user',
        foodId: (m['food_id'] as num).toInt(),
        foodName: (m['food_name'] as String).length > 200
            ? (m['food_name'] as String).substring(0, 200)
            : m['food_name'] as String,
        mealType: m['meal_type'] as String? ?? 'lunch',
        hour: ((m['hour'] as num?)?.toInt() ?? 12).clamp(0, 23),
        servingQuantity:
            ((m['serving_quantity'] as num).toDouble()).clamp(0.01, 500.0),
        unitName: m['unit_name'] as String? ?? 'serving',
        gramWeight: ((m['gram_weight'] as num).toDouble()).clamp(0.1, 20000.0),
        calories: ((m['calories'] as num).toDouble()).clamp(0.0, 20000.0),
        protein: ((m['protein'] as num).toDouble()).clamp(0.0, 2000.0),
        carbs: ((m['carbs'] as num).toDouble()).clamp(0.0, 3000.0),
        fat: ((m['fat'] as num).toDouble()).clamp(0.0, 2000.0),
        fiber: (((m['fiber'] as num?)?.toDouble()) ?? 0.0).clamp(0.0, 500.0),
        activeDaysMask: (m['active_days_mask'] as num?)?.toInt() ?? 127,
        isActive: (m['is_active'] as bool?) ?? true,
        lastLoggedDate: m['last_logged_date'] as String?,
        createdAt:
            m['created_at'] as String? ?? DateTime.now().toIso8601String(),
      );
}

/// Structured container for validated backup contents across all user data tables.
class DecodedBackup {
  const DecodedBackup({
    required this.schemaVersion,
    this.exportedAt,
    this.profile,
    required this.weightLogs,
    required this.foodLogs,
    this.workoutSessions = const [],
    this.expenditureHistory = const [],
    this.coachingCheckIns = const [],
    this.dayCompletions = const {},
    this.appSettings = const {},
    this.bodyMeasurements = const [],
    this.weeklyChallenges = const [],
    this.waterLogs = const [],
    this.fastingSessions = const [],
    this.customRecipes = const [],
    this.repeatItems = const [],
    this.dayNotes = const {},
    this.microGoals = const {},
    this.dailyBiometrics = const [],
    this.customFoods = const [],
  });

  final int schemaVersion;
  final String? exportedAt;
  final UserProfile? profile;
  final List<ScaleWeightEntry> weightLogs;
  final List<FoodLogEntry> foodLogs;
  final List<WorkoutSession> workoutSessions;
  final List<ExpenditureRecord> expenditureHistory;
  final List<CoachingCheckIn> coachingCheckIns;
  final Map<String, bool> dayCompletions;
  final Map<String, String> appSettings;
  final List<BodyMeasurementEntry> bodyMeasurements;
  final List<WeeklyChallengeModel> weeklyChallenges;
  final List<WaterLog> waterLogs;
  final List<FastingSession> fastingSessions;
  final List<CustomRecipe> customRecipes;
  final List<RepeatItemRecord> repeatItems;
  final Map<String, String> dayNotes;
  final Map<int, double> microGoals;
  final List<DailyBiometricsEntry> dailyBiometrics;
  final List<FoodItem> customFoods;
}
