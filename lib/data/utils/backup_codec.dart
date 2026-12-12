import 'dart:convert';
import 'dart:isolate';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database_expenditure.dart';
import 'package:sique/data/local/dao/biometrics_dao.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';

/// Archive encoder and decoder for Sique full database backups (.sique.json / .sique.enc).
/// Supports schema versions 1 through 8.
class BackupCodec {
  static const int currentSchemaVersion = 8;
  static const String appSignature = 'Sique';
  static const int maxJsonBytes = 25 * 1024 * 1024; // 25 MB hard cap

  static const int maxFoodLogs = 50000;
  static const int maxWeightLogs = 10000;
  static const int maxWorkoutSessions = 10000;
  static const int maxExpenditureHistory = 10000;
  static const int maxCoachingCheckIns = 2000;
  static const int maxDayCompletions = 10000;
  static const int maxAppSettings = 200;
  static const int maxBodyMeasurements = 5000;
  static const int maxWeeklyChallenges = 1000;
  static const int maxWaterLogs = 50000;
  static const int maxFastingSessions = 5000;
  static const int maxCustomRecipes = 1000;
  static const int maxRecipeIngredients = 200;
  static const int maxRepeatItems = 500;
  static const int maxDailyBiometrics = 10000;
  static const int maxCustomFoods = 5000;

  /// Formats a [DateTime] as a local calendar date (`yyyy-MM-dd`).
  static String formatLocalDate(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    return DateFormat('yyyy-MM-dd').format(local);
  }

  static double _clampFinite(
    num? raw,
    double min,
    double max, {
    double fallback = 0.0,
  }) {
    if (raw == null) return fallback;
    final v = raw.toDouble();
    if (!v.isFinite) return fallback;
    return v.clamp(min, max).toDouble();
  }

  static double? _clampOptionalFinite(num? raw, double min, double max) {
    if (raw == null) return null;
    final v = raw.toDouble();
    if (!v.isFinite) return null;
    return v.clamp(min, max).toDouble();
  }

  static String? _sanitizeHttpUrl(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if ((scheme != 'http' && scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// Offloads [decodeAndValidate] onto a background isolate so large backups
  /// never block the UI thread.
  static Future<DecodedBackup> decodeAndValidateAsync(String jsonContent) {
    return Isolate.run(() => decodeAndValidate(jsonContent));
  }

  /// Serializes complete backup snapshot (including Wave 4/5/6/8 lifestyle, biometrics, & recipes tables) to JSON.
  static String encodeBackup({
    required UserProfile profile,
    required List<FoodLogEntry> foodLogs,
    required List<ScaleWeightEntry> weightLogs,
    List<WorkoutSession> workoutSessions = const [],
    List<ExpenditureRecord> expenditureHistory = const [],
    List<CoachingCheckIn> coachingCheckIns = const [],
    Map<String, bool> dayCompletions = const {},
    Map<String, String> appSettings = const {},
    List<BodyMeasurementEntry> bodyMeasurements = const [],
    List<WeeklyChallengeModel> weeklyChallenges = const [],
    List<WaterLog> waterLogs = const [],
    List<FastingSession> fastingSessions = const [],
    List<CustomRecipe> customRecipes = const [],
    List<RepeatItemRecord> repeatItems = const [],
    Map<String, String> dayNotes = const {},
    Map<int, double> microGoals = const {},
    List<DailyBiometricsEntry> dailyBiometrics = const [],
    List<FoodItem> customFoods = const [],
  }) {
    final backup = {
      'app': appSignature,
      'backupVersion': 3,
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': profileToMap(profile),
      'foodLogs': foodLogs.map(foodLogToMap).toList(),
      'weightLogs': weightLogs.map(weightToMap).toList(),
      'workoutSessions': workoutSessions.map((w) => w.toMap()).toList(),
      'expenditureHistory': expenditureHistory.map((e) => e.toMap()).toList(),
      'coachingCheckIns': coachingCheckIns.map((c) => c.toJson()).toList(),
      'dayCompletions': dayCompletions,
      'appSettings': appSettings,
      'bodyMeasurements': bodyMeasurements.map((b) => b.toMap()).toList(),
      'weeklyChallenges': weeklyChallenges.map((c) => c.toMap()).toList(),
      'waterLogs': waterLogs.map((w) => w.toMap()).toList(),
      'fastingSessions': fastingSessions.map(fastingSessionToMap).toList(),
      'customRecipes': customRecipes.map(recipeToMap).toList(),
      'repeatItems': repeatItems.map(repeatItemToMap).toList(),
      'dayNotes': dayNotes,
      'microGoals': microGoals.map((k, v) => MapEntry(k.toString(), v)),
      'dailyBiometrics': dailyBiometrics.map((b) => b.toMap()).toList(),
      'customFoods': customFoods.map(foodToMap).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(backup);
  }

  /// Validates and decodes raw backup JSON string.
  /// Throws [FormatException] if structure or schema version is invalid.
  static DecodedBackup decodeAndValidate(String jsonContent) {
    if (jsonContent.length > maxJsonBytes ||
        utf8.encode(jsonContent).length > maxJsonBytes) {
      throw const FormatException(
        'Backup payload exceeds the 25 MB safety limit.',
      );
    }
    final decoded = json.decode(jsonContent);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup: root must be a JSON object');
    }

    if (decoded['app'] != appSignature) {
      throw const FormatException(
          'Invalid backup file: missing Sique app signature');
    }

    final rawSchema = decoded['schemaVersion'];
    final schemaVersion = rawSchema is int ? rawSchema : null;
    if (schemaVersion == null ||
        schemaVersion < 1 ||
        schemaVersion > currentSchemaVersion) {
      throw FormatException(
          'Incompatible backup schema version: ${schemaVersion ?? "unknown"} (Supported: <= $currentSchemaVersion)');
    }

    UserProfile? profile;
    if (decoded['profile'] is Map<String, dynamic>) {
      profile = profileFromMap(decoded['profile'] as Map<String, dynamic>);
    }

    final weightLogs = <ScaleWeightEntry>[];
    if (decoded['weightLogs'] is List) {
      final list = decoded['weightLogs'] as List;
      if (list.length > maxWeightLogs) {
        throw const FormatException('Backup exceeds maximum weight logs cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          weightLogs.add(weightFromMap(item));
        }
      }
    }

    final foodLogs = <FoodLogEntry>[];
    if (decoded['foodLogs'] is List) {
      final list = decoded['foodLogs'] as List;
      if (list.length > maxFoodLogs) {
        throw const FormatException('Backup exceeds maximum food logs cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          foodLogs.add(foodLogFromMap(item));
        }
      }
    }

    final workoutSessions = <WorkoutSession>[];
    if (decoded['workoutSessions'] is List) {
      final list = decoded['workoutSessions'] as List;
      if (list.length > maxWorkoutSessions) {
        throw const FormatException(
            'Backup exceeds maximum workout sessions cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          workoutSessions.add(WorkoutSession.fromMap(item));
        }
      }
    }

    final expenditureHistory = <ExpenditureRecord>[];
    if (decoded['expenditureHistory'] is List) {
      final list = decoded['expenditureHistory'] as List;
      if (list.length > maxExpenditureHistory) {
        throw const FormatException(
            'Backup exceeds maximum expenditure history cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          expenditureHistory.add(ExpenditureRecord(
            date: item['date'] as String,
            expenditureKcal: _clampFinite(
              item['expenditure_kcal'] as num?,
              500.0,
              15000.0,
              fallback: 2000.0,
            ),
            trendWeightKg: _clampFinite(
              item['trend_weight_kg'] as num?,
              20.0,
              350.0,
              fallback: 70.0,
            ),
            variance: _clampFinite(
              item['variance'] as num?,
              0.0,
              1000000.0,
              fallback: 100.0,
            ),
            confidence: _clampFinite(
              item['confidence'] as num?,
              0.0,
              1.0,
              fallback: 0.0,
            ),
          ));
        }
      }
    }

    final coachingCheckIns = <CoachingCheckIn>[];
    if (decoded['coachingCheckIns'] is List) {
      final list = decoded['coachingCheckIns'] as List;
      if (list.length > maxCoachingCheckIns) {
        throw const FormatException(
            'Backup exceeds maximum coaching check-ins cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          coachingCheckIns.add(CoachingCheckIn.fromJson(item));
        }
      }
    }

    final dayCompletions = <String, bool>{};
    if (decoded['dayCompletions'] is Map) {
      final rawMap = decoded['dayCompletions'] as Map;
      if (rawMap.length > maxDayCompletions) {
        throw const FormatException(
            'Backup exceeds maximum day completions cap.');
      }
      rawMap.forEach((k, v) {
        if (k is String && v is bool) {
          dayCompletions[k] = v;
        }
      });
    }

    final appSettings = <String, String>{};
    if (decoded['appSettings'] is Map) {
      final rawMap = decoded['appSettings'] as Map;
      if (rawMap.length > maxAppSettings) {
        throw const FormatException('Backup exceeds maximum app settings cap.');
      }
      rawMap.forEach((k, v) {
        if (k is String && v is String) {
          appSettings[k] = v;
        }
      });
    }

    final bodyMeasurements = <BodyMeasurementEntry>[];
    if (decoded['bodyMeasurements'] is List) {
      final list = decoded['bodyMeasurements'] as List;
      if (list.length > maxBodyMeasurements) {
        throw const FormatException(
            'Backup exceeds maximum body measurements cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          bodyMeasurements.add(bodyMeasurementFromMap(item));
        }
      }
    }

    final weeklyChallenges = <WeeklyChallengeModel>[];
    if (decoded['weeklyChallenges'] is List) {
      final list = decoded['weeklyChallenges'] as List;
      if (list.length > maxWeeklyChallenges) {
        throw const FormatException(
            'Backup exceeds maximum weekly challenges cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          weeklyChallenges.add(challengeFromMap(item));
        }
      }
    }

    final waterLogs = <WaterLog>[];
    if (decoded['waterLogs'] is List) {
      final list = decoded['waterLogs'] as List;
      if (list.length > maxWaterLogs) {
        throw const FormatException('Backup exceeds maximum water logs cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          waterLogs.add(waterLogFromMap(item));
        }
      }
    }

    final fastingSessions = <FastingSession>[];
    if (decoded['fastingSessions'] is List) {
      final list = decoded['fastingSessions'] as List;
      if (list.length > maxFastingSessions) {
        throw const FormatException(
            'Backup exceeds maximum fasting sessions cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          fastingSessions.add(fastingSessionFromMap(item));
        }
      }
    }

    final customRecipes = <CustomRecipe>[];
    if (decoded['customRecipes'] is List) {
      final list = decoded['customRecipes'] as List;
      if (list.length > maxCustomRecipes) {
        throw const FormatException(
            'Backup exceeds maximum custom recipes cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          customRecipes.add(recipeFromMap(item));
        }
      }
    }

    final repeatItems = <RepeatItemRecord>[];
    if (decoded['repeatItems'] is List) {
      final list = decoded['repeatItems'] as List;
      if (list.length > maxRepeatItems) {
        throw const FormatException('Backup exceeds maximum repeat items cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          repeatItems.add(repeatItemFromMap(item));
        }
      }
    }

    final dayNotes = <String, String>{};
    if (decoded['dayNotes'] is Map) {
      final isoDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
      (decoded['dayNotes'] as Map).forEach((k, v) {
        if (k is String &&
            isoDateRegex.hasMatch(k) &&
            v is String &&
            v.trim().isNotEmpty &&
            dayNotes.length < 10000) {
          final safeNote =
              v.trim().length > 1000 ? v.trim().substring(0, 1000) : v.trim();
          dayNotes[k] = safeNote;
        }
      });
    }

    final microGoals = <int, double>{};
    if (decoded['microGoals'] is Map) {
      (decoded['microGoals'] as Map).forEach((k, v) {
        final nid = int.tryParse(k.toString());
        if (nid != null &&
            nid > 0 &&
            v is num &&
            v.isFinite &&
            v > 0 &&
            v <= 100000 &&
            microGoals.length < 200) {
          microGoals[nid] = v.toDouble();
        }
      });
    }

    final dailyBiometrics = <DailyBiometricsEntry>[];
    if (decoded['dailyBiometrics'] is List) {
      final list = decoded['dailyBiometrics'] as List;
      if (list.length > maxDailyBiometrics) {
        throw const FormatException(
            'Backup exceeds maximum daily biometrics cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic> && item['date'] is String) {
          dailyBiometrics.add(DailyBiometricsEntry.fromMap(item));
        }
      }
    }

    final customFoods = <FoodItem>[];
    if (decoded['customFoods'] is List) {
      final list = decoded['customFoods'] as List;
      if (list.length > maxCustomFoods) {
        throw const FormatException('Backup exceeds maximum custom foods cap.');
      }
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          customFoods.add(foodFromMap(item));
        }
      }
    }

    return DecodedBackup(
      schemaVersion: schemaVersion,
      exportedAt: decoded['exportedAt'] as String?,
      profile: profile,
      weightLogs: weightLogs,
      foodLogs: foodLogs,
      workoutSessions: workoutSessions,
      expenditureHistory: expenditureHistory,
      coachingCheckIns: coachingCheckIns,
      dayCompletions: dayCompletions,
      appSettings: appSettings,
      bodyMeasurements: bodyMeasurements,
      weeklyChallenges: weeklyChallenges,
      waterLogs: waterLogs,
      fastingSessions: fastingSessions,
      customRecipes: customRecipes,
      repeatItems: repeatItems,
      dayNotes: dayNotes,
      microGoals: microGoals,
      dailyBiometrics: dailyBiometrics,
      customFoods: customFoods,
    );
  }

  // --- Profile Mapping ---

  static Map<String, dynamic> profileToMap(UserProfile p) => p.toMap();

  static UserProfile profileFromMap(Map<String, dynamic> map) {
    final p = UserProfile.fromMap(map);
    return p.copyWith(
      currentWeightKg:
          _clampFinite(p.currentWeightKg, 20.0, 350.0, fallback: 70.0),
      targetWeightKg:
          _clampFinite(p.targetWeightKg, 20.0, 350.0, fallback: 70.0),
      heightCm: _clampFinite(p.heightCm, 80.0, 260.0, fallback: 170.0),
      age: _clampFinite(p.age, 13.0, 120.0, fallback: 28.0).round(),
      weeklyRateOfChangePct:
          _clampFinite(p.weeklyRateOfChangePct, -2.5, 2.5, fallback: 0.0),
      calorieFloor:
          _clampFinite(p.calorieFloor, 800.0, 6000.0, fallback: 1200.0),
      baselineExpenditureKcal: _clampFinite(
          p.baselineExpenditureKcal, 800.0, 8000.0,
          fallback: 2200.0),
      customCalories: _clampOptionalFinite(p.customCalories, 800.0, 8000.0),
      customProteinGrams:
          _clampOptionalFinite(p.customProteinGrams, 20.0, 600.0),
      customCarbsGrams: _clampOptionalFinite(p.customCarbsGrams, 0.0, 1500.0),
      customFatGrams: _clampOptionalFinite(p.customFatGrams, 10.0, 400.0),
      dailyWaterTargetMl:
          _clampFinite(p.dailyWaterTargetMl, 500.0, 10000.0, fallback: 2500.0)
              .round(),
      neckCircumferenceCm:
          _clampOptionalFinite(p.neckCircumferenceCm, 20.0, 80.0),
    );
  }

  // --- Weight Mapping ---

  static Map<String, dynamic> weightToMap(ScaleWeightEntry w) => {
        'date': formatLocalDate(w.date),
        'weightKg': w.weightKg,
        'note': w.note,
        'source': w.source,
      };

  static ScaleWeightEntry weightFromMap(Map<String, dynamic> map) =>
      ScaleWeightEntry(
        date: DateTime.parse(map['date'] as String),
        weightKg: _clampFinite(
          map['weightKg'] as num?,
          20.0,
          350.0,
          fallback: 70.0,
        ),
        note: map['note'] as String?,
        source: map['source'] as String? ?? 'manual',
      );

  // --- Food Log Mapping ---

  static Map<String, dynamic> foodLogToMap(FoodLogEntry e) => {
        'id': e.id,
        'date': e.date,
        'mealType': e.mealType.name,
        'foodId': e.foodId,
        'foodName': e.foodName,
        'servingQuantity': e.servingQuantity,
        'unitName': e.unitName,
        'gramWeight': e.gramWeight,
        'calories': e.calories,
        'protein': e.protein,
        'carbs': e.carbs,
        'fat': e.fat,
        'fiber': e.fiber,
        'oilModifier': e.oilModifier.displayName,
        'loggedAt': e.loggedAt.toIso8601String(),
        'iconSvg': e.iconSvg,
      };

  static FoodLogEntry foodLogFromMap(Map<String, dynamic> map) {
    final oilMod = OilModifier.values.firstWhere(
      (o) =>
          o.displayName == map['oilModifier'] || o.name == map['oilModifier'],
      orElse: () => OilModifier.standard,
    );
    final meal = MealType.values.firstWhere(
      (m) => m.name == map['mealType'],
      orElse: () => MealType.lunch,
    );
    final clampedCalories = _clampFinite(map['calories'] as num?, 0.0, 20000.0);
    final clampedProtein = _clampFinite(map['protein'] as num?, 0.0, 2000.0);
    final clampedCarbs = _clampFinite(map['carbs'] as num?, 0.0, 3000.0);
    final clampedFat = _clampFinite(map['fat'] as num?, 0.0, 2000.0);
    final clampedFiber = _clampFinite(map['fiber'] as num?, 0.0, 500.0);
    final rawName = map['foodName'] as String? ?? 'Custom Food';
    return FoodLogEntry(
      id: map['id'] as int?,
      date: map['date'] as String,
      mealType: meal,
      foodId: (map['foodId'] as num?)?.toInt() ?? 0,
      foodName: rawName.length > 200 ? rawName.substring(0, 200) : rawName,
      servingQuantity:
          ((map['servingQuantity'] as num).toDouble()).clamp(0.01, 500.0),
      unitName: map['unitName'] as String? ?? 'serving',
      gramWeight: (((map['gramWeight'] as num?)?.toDouble()) ?? 100.0)
          .clamp(0.1, 20000.0),
      calories: clampedCalories,
      protein: clampedProtein,
      carbs: clampedCarbs,
      fat: clampedFat,
      fiber: clampedFiber,
      oilModifier: oilMod,
      loggedAt: DateTime.parse(map['loggedAt'] as String),
      iconSvg: map['iconSvg'] as String? ?? 'i1.svg',
    );
  }

  // --- Wave 4/5/6 Tables ---

  static BodyMeasurementEntry bodyMeasurementFromMap(Map<String, dynamic> m) =>
      BodyMeasurementEntry(
        id: m['id'] as String,
        userId: m['user_id'] as String? ?? 'default_user',
        date: DateTime.parse(m['date'] as String),
        waistCm: _clampOptionalFinite(m['waist_cm'] as num?, 30.0, 250.0),
        hipsCm: _clampOptionalFinite(m['hips_cm'] as num?, 40.0, 250.0),
        chestCm: _clampOptionalFinite(m['chest_cm'] as num?, 40.0, 250.0),
        neckCm: _clampOptionalFinite(m['neck_cm'] as num?, 20.0, 80.0),
        bicepsCm: _clampOptionalFinite(m['biceps_cm'] as num?, 15.0, 100.0),
        thighCm: _clampOptionalFinite(m['thigh_cm'] as num?, 25.0, 150.0),
        bodyFatPct: _clampOptionalFinite(m['body_fat_pct'] as num?, 2.0, 70.0),
        source: m['source'] as String? ?? 'manual',
        notes: m['notes'] as String?,
        loggedAt: DateTime.parse(m['logged_at'] as String),
      );

  static WeeklyChallengeModel challengeFromMap(Map<String, dynamic> m) =>
      WeeklyChallengeModel.fromMap(m);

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
      caloriesPer100g: _clampFinite(m['caloriesPer100g'] as num?, 0.0, 1000.0),
      proteinPer100g: _clampFinite(m['proteinPer100g'] as num?, 0.0, 100.0),
      carbsPer100g: _clampFinite(m['carbsPer100g'] as num?, 0.0, 100.0),
      fatPer100g: _clampFinite(m['fatPer100g'] as num?, 0.0, 100.0),
      fiberPer100g: _clampFinite(m['fiberPer100g'] as num?, 0.0, 100.0),
      iconSvg: m['iconSvg'] as String? ?? 'i1.svg',
      source: m['source'] as String? ?? 'Custom',
      aliases: m['aliases'] as String? ?? '',
      isVerified: m['isVerified'] as bool? ?? false,
      dietTags: m['diet_tags'] as String?,
      allergenTags: m['allergen_tags'] as String?,
      tagsVerified: (m['tags_verified'] as num?)?.toInt() ?? 0,
      isSingleIngredient: (m['is_single_ingredient'] as num?)?.toInt() ?? 0,
    );
  }

  static WaterLog waterLogFromMap(Map<String, dynamic> m) => WaterLog(
        userId: m['user_id'] as String? ?? 'default_user',
        date: m['date'] as String,
        amountMl: _clampFinite(m['amount_ml'] as num?, 0.0, 20000.0).round(),
        loggedAt: DateTime.parse(m['logged_at'] as String),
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
        startTime: DateTime.parse(m['start_time'] as String),
        targetEndTime: DateTime.parse(m['target_end_time'] as String),
        actualEndTime: m['actual_end_time'] != null
            ? DateTime.parse(m['actual_end_time'] as String)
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
        .take(maxRecipeIngredients);
    return CustomRecipe(
      id: m['id'] as String,
      userId: m['user_id'] as String? ?? 'default_user',
      name: rawName.length > 200 ? rawName.substring(0, 200) : rawName,
      servings: _clampFinite(
        m['servings'] as num?,
        1.0,
        1000.0,
        fallback: 1.0,
      ).round(),
      totalWeightG:
          _clampOptionalFinite(m['total_weight_g'] as num?, 0.1, 100000.0),
      cookedWeightG:
          _clampOptionalFinite(m['cooked_weight_g'] as num?, 0.1, 100000.0),
      prepInstructions: m['prep_instructions'] as String?,
      sourceUrl: _sanitizeHttpUrl(m['source_url']),
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
      ingredients: rawIngredients
          .map((i) => RecipeIngredient(
                id: i['id'] as String,
                recipeId: i['recipe_id'] as String,
                foodId: (i['food_id'] as num).toInt(),
                foodName: (i['food_name'] as String).length > 200
                    ? (i['food_name'] as String).substring(0, 200)
                    : i['food_name'] as String,
                servingQuantity: _clampFinite(
                  i['serving_quantity'] as num?,
                  0.01,
                  500.0,
                  fallback: 1.0,
                ),
                unitName: i['unit_name'] as String,
                gramWeight: _clampFinite(
                  i['gram_weight'] as num?,
                  0.1,
                  20000.0,
                  fallback: 100.0,
                ),
                calories: _clampFinite(i['calories'] as num?, 0.0, 20000.0),
                protein: _clampFinite(i['protein'] as num?, 0.0, 2000.0),
                carbs: _clampFinite(i['carbs'] as num?, 0.0, 3000.0),
                fat: _clampFinite(i['fat'] as num?, 0.0, 2000.0),
                fiber: _clampFinite(i['fiber'] as num?, 0.0, 500.0),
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
