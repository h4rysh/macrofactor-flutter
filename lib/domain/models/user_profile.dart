import 'dart:math' as math;
import 'package:flutter/foundation.dart';

/// Primary goal for diet configuration.
enum GoalType {
  fatLoss('Fat Loss'),
  maintenance('Maintenance'),
  muscleGain('Muscle Gain');

  const GoalType(this.displayName);
  final String displayName;
}

/// Coaching program mode.
/// Coached: Algorithmic adjustments weekly based on Bayesian expenditure.
/// Collaborative: Algorithmic expenditure with customizable macro distributions.
/// Manual: Fixed targets set directly by user.
enum ProgramMode {
  coached('Coached (Algorithmic)'),
  collaborative('Collaborative'),
  manual('Manual Targets');

  const ProgramMode(this.displayName);
  final String displayName;
}

/// Protein target recommendation tier.
enum ProteinPreference {
  moderate('Moderate (1.6 g/kg)', 1.6),
  high('High (2.0 g/kg)', 2.0),
  extraHigh('Extra High (2.4 g/kg)', 2.4);

  const ProteinPreference(this.displayName, this.gramsPerKg);
  final String displayName;
  final double gramsPerKg;
}

/// Target macronutrient distribution.
@immutable
class MacroTarget {
  const MacroTarget({
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  double get targetCalories => calories;
  double get targetProteinGrams => proteinGrams;
  double get targetCarbsGrams => carbsGrams;
  double get targetFatGrams => fatGrams;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MacroTarget &&
          runtimeType == other.runtimeType &&
          calories == other.calories &&
          proteinGrams == other.proteinGrams &&
          carbsGrams == other.carbsGrams &&
          fatGrams == other.fatGrams;

  @override
  int get hashCode => Object.hash(calories, proteinGrams, carbsGrams, fatGrams);
}

typedef MacroTargets = MacroTarget;

/// User profile and active coaching program.
@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.currentWeightKg,
    required this.targetWeightKg,
    required this.heightCm,
    required this.age,
    required this.isMale,
    required this.goalType,
    required this.programMode,
    required this.weeklyRateOfChangePct,
    required this.proteinPreference,
    required this.calorieFloor,
    required this.baselineExpenditureKcal,
    this.customCalories,
    this.customProteinGrams,
    this.customCarbsGrams,
    this.customFatGrams,
    this.dateOfBirth,
    this.dietType = 'standard',
    this.calorieFloorType = 'standard',
    this.liftingExperience = 'beginner',
    this.cardioExperience = 'beginner',
    this.bodyFatRange,
    this.weightHistoryMax,
    this.distributionMode = 'even',
    this.recentWeightTrend = 'stable',
    this.exerciseFrequency = '1-3',
    this.dailyActivity = 'moderate',
    this.reverseDietPacing = 'none',
    this.isInDietBreak = false,
    this.dailyWaterTargetMl = 2500,
    this.defaultFastingProtocol = 'none',
    this.periWorkoutTimingEnabled = false,
    this.neckCircumferenceCm,
    this.allergies = const {},
  });

  static const List<String> canonicalAllergens = [
    'nuts',
    'shellfish',
    'gluten',
    'soy',
    'dairy',
  ];

  /// Parses serialized allergy tags from either a JSON list or a delimited string.
  static Set<String> parseAllergies(Object? raw) {
    if (raw == null) return const {};
    if (raw is Iterable) {
      final parsed = raw
          .whereType<String>()
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
      return parsed.isEmpty ? const {} : Set.unmodifiable(parsed);
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return const {};
      final parsed = trimmed
          .split(RegExp(r'[,|]'))
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
      return parsed.isEmpty ? const {} : Set.unmodifiable(parsed);
    }
    return const {};
  }

  /// Serializes user allergies deterministically for SQLite `user_profile.allergies`.
  static String serializeAllergiesForDb(Set<String> allergies) {
    if (allergies.isEmpty) return '';
    final sorted = allergies
        .map((a) => a.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return sorted.join(',');
  }

  final String id;
  final String name;
  final double currentWeightKg;
  final double targetWeightKg;
  final double heightCm;
  final int age;
  final String? dateOfBirth;
  final bool isMale;
  final GoalType goalType;
  final ProgramMode programMode;
  final double weeklyRateOfChangePct; // e.g., -0.5% of bodyweight per week
  final ProteinPreference proteinPreference;
  final double calorieFloor; // Safety floor e.g. 1200 kcal
  final double baselineExpenditureKcal;
  final double? customCalories;
  final double? customProteinGrams;
  final double? customCarbsGrams;
  final double? customFatGrams;
  final String dietType;
  final String calorieFloorType;
  final String liftingExperience;
  final String cardioExperience;
  final String? bodyFatRange;
  final double? weightHistoryMax;
  final String distributionMode;
  final String recentWeightTrend;
  final String exerciseFrequency;
  final String dailyActivity;
  final String reverseDietPacing;
  final bool isInDietBreak;
  final int dailyWaterTargetMl;
  final String defaultFastingProtocol;
  final bool periWorkoutTimingEnabled;
  final double? neckCircumferenceCm;
  final Set<String> allergies;

  /// Calculates dynamic daily calorie and macro targets given current Bayesian expenditure.
  MacroTarget calculateTargetMacros(double currentExpenditureKcal) {
    final safeExpenditure =
        currentExpenditureKcal.isFinite && currentExpenditureKcal > 0
            ? currentExpenditureKcal
            : 2000.0;
    final safeWeightKg = (currentWeightKg.isFinite && currentWeightKg > 0)
        ? currentWeightKg
        : 70.0;

    if (programMode == ProgramMode.manual &&
        customCalories != null &&
        customCalories!.isFinite) {
      final totalCals = customCalories!.clamp(400.0, 10000.0).roundToDouble();
      var pG = customProteinGrams ??
          (proteinPreference.gramsPerKg * safeWeightKg).roundToDouble();
      final lowerFatBound = totalCals * 0.25 / 9.0;
      final upperFatBound =
          math.max(lowerFatBound, math.max(150.0, totalCals * 0.35 / 9.0));
      var fG = customFatGrams ??
          (safeWeightKg * 0.7)
              .clamp(math.min(lowerFatBound, upperFatBound),
                  math.max(lowerFatBound, upperFatBound))
              .roundToDouble();
      if (customProteinGrams == null || customFatGrams == null) {
        final maxProteinFat = totalCals;
        if ((pG * 4.0) + (fG * 9.0) > maxProteinFat && customFatGrams == null) {
          fG = math.max(
              20.0, ((maxProteinFat - (pG * 4.0)) / 9.0).floorToDouble());
        }
        if ((pG * 4.0) + (fG * 9.0) > maxProteinFat &&
            customProteinGrams == null) {
          pG = math.max(
              30.0, ((maxProteinFat - (fG * 9.0)) / 4.0).floorToDouble());
        }
      }
      final remainingCals =
          (totalCals - (pG * 4.0) - (fG * 9.0)).clamp(0.0, double.infinity);
      final cG = customCarbsGrams ?? (remainingCals / 4.0).roundToDouble();

      return MacroTarget(
        calories: totalCals,
        proteinGrams: pG,
        carbsGrams: cG,
        fatGrams: fG,
      );
    }

    // 1 kg body mass delta ~= 7700 kcal
    // Weekly kg change = currentWeightKg * (weeklyRateOfChangePct / 100.0)
    // Daily deficit/surplus = (weeklyKg * 7700) / 7 days = weeklyKg * 1100 kcal
    double dailyEnergyDeltaKcal;

    switch (goalType) {
      case GoalType.fatLoss:
        final weeklyKgLoss =
            safeWeightKg * (weeklyRateOfChangePct.abs() / 100.0);
        dailyEnergyDeltaKcal = -(weeklyKgLoss * 1100.0);
        break;
      case GoalType.maintenance:
        dailyEnergyDeltaKcal = 0.0;
        break;
      case GoalType.muscleGain:
        final weeklyKgGain =
            safeWeightKg * (weeklyRateOfChangePct.abs() / 100.0);
        dailyEnergyDeltaKcal = (weeklyKgGain * 1100.0);
        break;
    }

    final rawTargetCalories = safeExpenditure + dailyEnergyDeltaKcal;
    final effectiveFloor = math.min(calorieFloor, 6000.0);
    final targetCalories = rawTargetCalories.clamp(
        effectiveFloor, math.max(effectiveFloor, 6000.0));

    // Protein Target: gramsPerKg * currentWeightKg
    final proteinGrams =
        (proteinPreference.gramsPerKg * currentWeightKg).roundToDouble();
    final proteinCalories = proteinGrams * 4.0;

    // Fat minimum: 25% of total calories, or 0.7g/kg minimum.
    // Dynamically adjust upper bound so upper >= lower and never throws ArgumentError.
    final minFatCalories = targetCalories * 0.25;
    final lowerFatBound = minFatCalories / 9.0;
    final upperFatBound =
        math.max(lowerFatBound, math.max(150.0, targetCalories * 0.35 / 9.0));
    final minFatGrams = (currentWeightKg * 0.7).clamp(
      math.min(lowerFatBound, upperFatBound),
      math.max(lowerFatBound, upperFatBound),
    );
    final fatCalories = minFatGrams * 9.0;

    // Remaining calories allocated to carbohydrates
    final remainingCalories = (targetCalories - proteinCalories - fatCalories)
        .clamp(0.0, double.infinity);
    final carbsGrams = (remainingCalories / 4.0).roundToDouble();

    return MacroTarget(
      calories: targetCalories.roundToDouble(),
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: minFatGrams.roundToDouble(),
    );
  }

  UserProfile copyWith({
    String? id,
    String? name,
    double? currentWeightKg,
    double? targetWeightKg,
    double? heightCm,
    int? age,
    String? dateOfBirth,
    bool? isMale,
    GoalType? goalType,
    ProgramMode? programMode,
    double? weeklyRateOfChangePct,
    ProteinPreference? proteinPreference,
    double? calorieFloor,
    double? baselineExpenditureKcal,
    double? customCalories,
    double? customProteinGrams,
    double? customCarbsGrams,
    double? customFatGrams,
    String? dietType,
    String? calorieFloorType,
    String? liftingExperience,
    String? cardioExperience,
    String? bodyFatRange,
    double? weightHistoryMax,
    String? distributionMode,
    String? recentWeightTrend,
    String? exerciseFrequency,
    String? dailyActivity,
    String? reverseDietPacing,
    bool? isInDietBreak,
    int? dailyWaterTargetMl,
    String? defaultFastingProtocol,
    bool? periWorkoutTimingEnabled,
    double? neckCircumferenceCm,
    Set<String>? allergies,
    bool clearCustom = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      currentWeightKg: currentWeightKg ?? this.currentWeightKg,
      targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      heightCm: heightCm ?? this.heightCm,
      age: age ?? this.age,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      isMale: isMale ?? this.isMale,
      goalType: goalType ?? this.goalType,
      programMode: programMode ?? this.programMode,
      weeklyRateOfChangePct:
          weeklyRateOfChangePct ?? this.weeklyRateOfChangePct,
      proteinPreference: proteinPreference ?? this.proteinPreference,
      calorieFloor: calorieFloor ?? this.calorieFloor,
      baselineExpenditureKcal:
          baselineExpenditureKcal ?? this.baselineExpenditureKcal,
      customCalories:
          clearCustom ? null : (customCalories ?? this.customCalories),
      customProteinGrams:
          clearCustom ? null : (customProteinGrams ?? this.customProteinGrams),
      customCarbsGrams:
          clearCustom ? null : (customCarbsGrams ?? this.customCarbsGrams),
      customFatGrams:
          clearCustom ? null : (customFatGrams ?? this.customFatGrams),
      dietType: dietType ?? this.dietType,
      calorieFloorType: calorieFloorType ?? this.calorieFloorType,
      liftingExperience: liftingExperience ?? this.liftingExperience,
      cardioExperience: cardioExperience ?? this.cardioExperience,
      bodyFatRange: bodyFatRange ?? this.bodyFatRange,
      weightHistoryMax: weightHistoryMax ?? this.weightHistoryMax,
      distributionMode: distributionMode ?? this.distributionMode,
      recentWeightTrend: recentWeightTrend ?? this.recentWeightTrend,
      exerciseFrequency: exerciseFrequency ?? this.exerciseFrequency,
      dailyActivity: dailyActivity ?? this.dailyActivity,
      reverseDietPacing: reverseDietPacing ?? this.reverseDietPacing,
      isInDietBreak: isInDietBreak ?? this.isInDietBreak,
      dailyWaterTargetMl: dailyWaterTargetMl ?? this.dailyWaterTargetMl,
      defaultFastingProtocol:
          defaultFastingProtocol ?? this.defaultFastingProtocol,
      periWorkoutTimingEnabled:
          periWorkoutTimingEnabled ?? this.periWorkoutTimingEnabled,
      neckCircumferenceCm: neckCircumferenceCm ?? this.neckCircumferenceCm,
      allergies: allergies ?? this.allergies,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'currentWeightKg': currentWeightKg,
        'targetWeightKg': targetWeightKg,
        'heightCm': heightCm,
        'age': age,
        'dateOfBirth': dateOfBirth,
        'isMale': isMale,
        'goalType': goalType.name,
        'programMode': programMode.name,
        'weeklyRateOfChangePct': weeklyRateOfChangePct,
        'proteinPreference': proteinPreference.name,
        'calorieFloor': calorieFloor,
        'baselineExpenditureKcal': baselineExpenditureKcal,
        'customCalories': customCalories,
        'customProteinGrams': customProteinGrams,
        'customCarbsGrams': customCarbsGrams,
        'customFatGrams': customFatGrams,
        'dietType': dietType,
        'calorieFloorType': calorieFloorType,
        'liftingExperience': liftingExperience,
        'cardioExperience': cardioExperience,
        'bodyFatRange': bodyFatRange,
        'weightHistoryMax': weightHistoryMax,
        'distributionMode': distributionMode,
        'recentWeightTrend': recentWeightTrend,
        'exerciseFrequency': exerciseFrequency,
        'dailyActivity': dailyActivity,
        'reverseDietPacing': reverseDietPacing,
        'isInDietBreak': isInDietBreak,
        'dailyWaterTargetMl': dailyWaterTargetMl,
        'defaultFastingProtocol': defaultFastingProtocol,
        'periWorkoutTimingEnabled': periWorkoutTimingEnabled,
        'neckCircumferenceCm': neckCircumferenceCm,
        'allergies': (allergies
            .map((a) => a.trim().toLowerCase())
            .where((a) => a.isNotEmpty)
            .toSet()
            .toList()
          ..sort()),
      };

  Map<String, dynamic> toJson() => toMap();

  factory UserProfile.fromJson(Map<String, dynamic> json) =>
      UserProfile.fromMap(json);

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        id: map['id'] as String? ?? 'active_user',
        name: map['name'] as String? ?? 'Athlete',
        currentWeightKg: (map['currentWeightKg'] as num?)?.toDouble() ?? 75.0,
        targetWeightKg: (map['targetWeightKg'] as num?)?.toDouble() ?? 70.0,
        heightCm: (map['heightCm'] as num?)?.toDouble() ?? 175.0,
        age: (map['age'] as num?)?.toInt() ?? 28,
        dateOfBirth: map['dateOfBirth'] as String?,
        isMale: map['isMale'] as bool? ?? true,
        goalType: GoalType.values.firstWhere(
          (g) => g.name == map['goalType'],
          orElse: () => GoalType.fatLoss,
        ),
        programMode: ProgramMode.values.firstWhere(
          (p) => p.name == map['programMode'],
          orElse: () => ProgramMode.coached,
        ),
        weeklyRateOfChangePct:
            (map['weeklyRateOfChangePct'] as num?)?.toDouble() ?? -0.5,
        proteinPreference: ProteinPreference.values.firstWhere(
          (p) => p.name == map['proteinPreference'],
          orElse: () => ProteinPreference.high,
        ),
        calorieFloor: (map['calorieFloor'] as num?)?.toDouble() ?? 1500.0,
        baselineExpenditureKcal:
            (map['baselineExpenditureKcal'] as num?)?.toDouble() ?? 2400.0,
        customCalories: (map['customCalories'] as num?)?.toDouble(),
        customProteinGrams: (map['customProteinGrams'] as num?)?.toDouble(),
        customCarbsGrams: (map['customCarbsGrams'] as num?)?.toDouble(),
        customFatGrams: (map['customFatGrams'] as num?)?.toDouble(),
        dietType: map['dietType'] as String? ?? 'standard',
        calorieFloorType: map['calorieFloorType'] as String? ?? 'standard',
        liftingExperience: map['liftingExperience'] as String? ?? 'beginner',
        cardioExperience: map['cardioExperience'] as String? ?? 'beginner',
        bodyFatRange: map['bodyFatRange'] as String?,
        weightHistoryMax: (map['weightHistoryMax'] as num?)?.toDouble(),
        distributionMode: map['distributionMode'] as String? ?? 'even',
        recentWeightTrend: map['recentWeightTrend'] as String? ?? 'stable',
        exerciseFrequency: map['exerciseFrequency'] as String? ?? '1-3',
        dailyActivity: map['dailyActivity'] as String? ?? 'moderate',
        reverseDietPacing: map['reverseDietPacing'] as String? ?? 'none',
        isInDietBreak: map['isInDietBreak'] as bool? ?? false,
        dailyWaterTargetMl:
            (map['dailyWaterTargetMl'] as num?)?.toInt() ?? 2500,
        defaultFastingProtocol:
            map['defaultFastingProtocol'] as String? ?? 'none',
        periWorkoutTimingEnabled:
            map['periWorkoutTimingEnabled'] as bool? ?? false,
        neckCircumferenceCm: (map['neckCircumferenceCm'] as num?)?.toDouble(),
        allergies: parseAllergies(map['allergies']),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfile &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          currentWeightKg == other.currentWeightKg &&
          targetWeightKg == other.targetWeightKg &&
          heightCm == other.heightCm &&
          age == other.age &&
          dateOfBirth == other.dateOfBirth &&
          isMale == other.isMale &&
          goalType == other.goalType &&
          programMode == other.programMode &&
          weeklyRateOfChangePct == other.weeklyRateOfChangePct &&
          proteinPreference == other.proteinPreference &&
          calorieFloor == other.calorieFloor &&
          baselineExpenditureKcal == other.baselineExpenditureKcal &&
          customCalories == other.customCalories &&
          customProteinGrams == other.customProteinGrams &&
          customCarbsGrams == other.customCarbsGrams &&
          customFatGrams == other.customFatGrams &&
          dietType == other.dietType &&
          calorieFloorType == other.calorieFloorType &&
          liftingExperience == other.liftingExperience &&
          cardioExperience == other.cardioExperience &&
          bodyFatRange == other.bodyFatRange &&
          weightHistoryMax == other.weightHistoryMax &&
          distributionMode == other.distributionMode &&
          recentWeightTrend == other.recentWeightTrend &&
          exerciseFrequency == other.exerciseFrequency &&
          dailyActivity == other.dailyActivity &&
          reverseDietPacing == other.reverseDietPacing &&
          isInDietBreak == other.isInDietBreak &&
          dailyWaterTargetMl == other.dailyWaterTargetMl &&
          defaultFastingProtocol == other.defaultFastingProtocol &&
          periWorkoutTimingEnabled == other.periWorkoutTimingEnabled &&
          neckCircumferenceCm == other.neckCircumferenceCm &&
          setEquals(allergies, other.allergies);

  @override
  int get hashCode => Object.hashAll([
        id,
        name,
        currentWeightKg,
        targetWeightKg,
        heightCm,
        age,
        dateOfBirth,
        isMale,
        goalType,
        programMode,
        weeklyRateOfChangePct,
        proteinPreference,
        calorieFloor,
        baselineExpenditureKcal,
        customCalories,
        customProteinGrams,
        customCarbsGrams,
        customFatGrams,
        dietType,
        calorieFloorType,
        liftingExperience,
        cardioExperience,
        bodyFatRange,
        weightHistoryMax,
        distributionMode,
        recentWeightTrend,
        exerciseFrequency,
        dailyActivity,
        reverseDietPacing,
        isInDietBreak,
        dailyWaterTargetMl,
        defaultFastingProtocol,
        periWorkoutTimingEnabled,
        neckCircumferenceCm,
        Object.hashAllUnordered(allergies),
      ]);
}
