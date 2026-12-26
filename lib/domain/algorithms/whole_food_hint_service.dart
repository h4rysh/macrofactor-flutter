import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/whole_food_hint_classifier.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/nutrition/food_catalog_tagger.dart';
import 'package:sqlite3/common.dart';

/// Whole-food candidate suggestion attached to a `nutrient_gap` challenge.
@immutable
class WholeFoodHint {
  const WholeFoodHint({
    required this.foodId,
    required this.name,
    required this.subgroup,
    required this.unitName,
    required this.servingGrams,
    required this.servingsPerDay,
    required this.kcalTotal,
    required this.nutrientAmountTotal,
    required this.badge,
  });

  final int foodId;
  final String name;
  final String subgroup;
  final String unitName;
  final double servingGrams;
  final int servingsPerDay;
  final double kcalTotal;
  final double nutrientAmountTotal;
  final String badge;
}

class _RawFoodCandidate {
  const _RawFoodCandidate({
    required this.foodId,
    required this.name,
    required this.category,
    required this.source,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.dietTags,
    required this.allergenTags,
    required this.tagsVerified,
    required this.isSingleIngredient,
    required this.amountPer100g,
    required this.servingUnitName,
    required this.servingGrams,
  });

  final int foodId;
  final String name;
  final String category;
  final String source;
  final double caloriesPer100g;
  final double proteinPer100g;
  final String? dietTags;
  final String? allergenTags;
  final int tagsVerified;
  final int isSingleIngredient;
  final double amountPer100g;
  final String servingUnitName;
  final double servingGrams;
}

/// Diet- and allergen-safe single-ingredient whole-food hint discovery and
/// per-food serving cap calculator.
class WholeFoodHintService {
  const WholeFoodHintService._();

  static const Set<String> authoritativeSources = {
    'ICMR-NIN IFCT 2017',
    'ICMR_NIN_USDA',
  };

  /// Clamps daily calorie target into a safe `[1000, 6000]` kcal window.
  static double resolveSafeKcalTarget(double? kcalTarget) =>
      WholeFoodHintClassifier.resolveSafeKcalTarget(kcalTarget);

  /// Strips trailing `(Standard 100g)` / `(Fresh Raw)` qualifiers.
  static String shortFoodName(String name) =>
      WholeFoodHintClassifier.shortFoodName(name);

  /// Queries [db] for up to 3 diet- and allergen-safe single-ingredient
  /// whole-food hints from distinct food classes/subgroups for [nutrientId].
  static List<WholeFoodHint> findWholeFoodHintsForNutrient({
    required CommonDatabase db,
    required int nutrientId,
    int? secondaryNutrientId,
    required String dietType,
    required Set<String> userAllergies,
    required double dailyCalorieTargetKcal,
    required double gapAmount,
    required double targetRda,
    Set<int> recent30dFoodIds = const {},
    int seed = 0,
  }) {
    final normalizedDiet = ChallengeTemplateSpec.normalizeDietType(dietType);
    if (!WholeFoodHintClassifier.isNutrientAllowedForDiet(
      nutrientId,
      normalizedDiet,
    )) {
      return const [];
    }
    if (targetRda <= 0) return const [];

    final isAdditivePair =
        secondaryNutrientId != null &&
        ChallengeCatalogDefinitions.fishOnlyNutrientIds.containsAll({
          nutrientId,
          secondaryNutrientId,
        });

    final String sql;
    final List<Object?> args;
    if (isAdditivePair) {
      // EPA (28) + DHA (29) are additive marine omega-3s; sum both amounts.
      sql = '''
        SELECT f.id AS id, f.name AS name, f.category AS category, f.source AS source,
               f.calories AS calories, f.protein AS protein,
               f.diet_tags AS diet_tags, f.allergen_tags AS allergen_tags,
               f.tags_verified AS tags_verified,
               f.is_single_ingredient AS is_single_ingredient,
               SUM(fn.amount_per_100g) AS amount_per_100g
        FROM foods f
        INNER JOIN food_nutrients fn ON fn.food_id = f.id
        WHERE f.is_single_ingredient = 1
          AND f.tags_verified = 1
          AND f.source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')
          AND fn.nutrient_id IN (?, ?)
          AND fn.amount_per_100g > 0
        GROUP BY f.id;
      ''';
      args = [nutrientId, secondaryNutrientId];
    } else if (secondaryNutrientId != null) {
      // Paired non-additive nutrients (e.g. Leucine 33 + Lysine 36): require
      // primary amount directly while ensuring secondary nutrient is present.
      sql = '''
        SELECT f.id AS id, f.name AS name, f.category AS category, f.source AS source,
               f.calories AS calories, f.protein AS protein,
               f.diet_tags AS diet_tags, f.allergen_tags AS allergen_tags,
               f.tags_verified AS tags_verified,
               f.is_single_ingredient AS is_single_ingredient,
               fn.amount_per_100g AS amount_per_100g
        FROM foods f
        INNER JOIN food_nutrients fn ON fn.food_id = f.id
        WHERE f.is_single_ingredient = 1
          AND f.tags_verified = 1
          AND f.source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')
          AND fn.nutrient_id = ?
          AND fn.amount_per_100g > 0
          AND EXISTS (
            SELECT 1 FROM food_nutrients fn2
            WHERE fn2.food_id = f.id
              AND fn2.nutrient_id = ?
              AND fn2.amount_per_100g > 0
          );
      ''';
      args = [nutrientId, secondaryNutrientId];
    } else {
      sql = '''
        SELECT f.id AS id, f.name AS name, f.category AS category, f.source AS source,
               f.calories AS calories, f.protein AS protein,
               f.diet_tags AS diet_tags, f.allergen_tags AS allergen_tags,
               f.tags_verified AS tags_verified,
               f.is_single_ingredient AS is_single_ingredient,
               fn.amount_per_100g AS amount_per_100g
        FROM foods f
        INNER JOIN food_nutrients fn ON fn.food_id = f.id
        WHERE f.is_single_ingredient = 1
          AND f.tags_verified = 1
          AND f.source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')
          AND fn.nutrient_id = ?
          AND fn.amount_per_100g > 0;
      ''';
      args = [nutrientId];
    }

    final rawStmt = db.prepare(sql);
    try {
      final unitsByFood = WholeFoodHintClassifier.loadPortionUnitsByFood(db);
      final kcalCap = math.min(
        250.0,
        0.12 * resolveSafeKcalTarget(dailyCalorieTargetKcal),
      );
      final candidates = _buildCompatibleCandidates(
        rows: rawStmt.select(args),
        unitsByFood: unitsByFood,
        normalizedDiet: normalizedDiet,
        userAllergies: userAllergies,
        kcalCap: kcalCap,
        requireAuthoritativeSource: true,
        amountColumn: 'amount_per_100g',
      );

      final targetContribution = gapAmount.clamp(
        0.15 * targetRda,
        0.50 * targetRda,
      );

      return _rankAndSelectDiverseHints(
        candidates: candidates,
        targetContribution: targetContribution,
        minMeaningfulContribution: 0.15 * targetRda,
        kcalCap: kcalCap,
        recent30dFoodIds: recent30dFoodIds,
        seed: seed,
        isProteinGap: false,
      );
    } finally {
      rawStmt.close();
    }
  }

  /// Queries [db] for up to 3 diet- and allergen-safe single-ingredient
  /// protein whole-food hints for protein shortfall challenges.
  static List<WholeFoodHint> findWholeFoodHintsForProtein({
    required CommonDatabase db,
    required String dietType,
    required Set<String> userAllergies,
    required double dailyCalorieTargetKcal,
    required double proteinGapG,
    Set<int> recent30dFoodIds = const {},
    int seed = 0,
  }) {
    final normalizedDiet = ChallengeTemplateSpec.normalizeDietType(dietType);
    final rawStmt = db.prepare('''
      SELECT id, name, category, source, calories, protein,
             diet_tags, allergen_tags, tags_verified, is_single_ingredient
      FROM foods
      WHERE is_single_ingredient = 1
        AND tags_verified = 1
        AND source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')
        AND protein >= 10.0;
    ''');

    try {
      final unitsByFood = WholeFoodHintClassifier.loadPortionUnitsByFood(db);
      final kcalCap = math.min(
        250.0,
        0.12 * resolveSafeKcalTarget(dailyCalorieTargetKcal),
      );
      final candidates = _buildCompatibleCandidates(
        rows: rawStmt.select(),
        unitsByFood: unitsByFood,
        normalizedDiet: normalizedDiet,
        userAllergies: userAllergies,
        kcalCap: kcalCap,
        requireAuthoritativeSource: true,
        amountColumn: 'protein',
      );

      final targetContribution = proteinGapG.clamp(12.0, 35.0);
      return _rankAndSelectDiverseHints(
        candidates: candidates,
        targetContribution: targetContribution,
        minMeaningfulContribution: 10.0,
        kcalCap: kcalCap,
        recent30dFoodIds: recent30dFoodIds,
        seed: seed,
        isProteinGap: true,
      );
    } finally {
      rawStmt.close();
    }
  }

  /// Queries local SQLite foods to suggest up to 3 diet- and allergen-safe
  /// actionable foods for [challenge], reading `user_profile` from [db] when
  /// [dietType] or [userAllergies] are omitted.
  static List<({String name, String badge})> suggestFixingFoods(
    AppDatabase db,
    WeeklyChallengeModel challenge, {
    String? dietType,
    Set<String>? userAllergies,
    double? dailyCalorieTargetKcal,
  }) {
    final profileCtx = _resolveProfileContext(
      db,
      userId: challenge.userId,
      dietType: dietType,
      userAllergies: userAllergies,
      dailyCalorieTargetKcal: dailyCalorieTargetKcal,
    );
    final normalizedDiet = profileCtx.dietType;
    final normalizedAllergies = profileCtx.allergies;
    final kcalCap = math.min(
      250.0,
      0.12 * resolveSafeKcalTarget(profileCtx.kcalTarget),
    );
    final unitsByFood = WholeFoodHintClassifier.loadPortionUnitsByFood(
      db.rawDb,
    );
    final hintServings = _parseHintServingsFromPayload(challenge.rulePayload);

    final hintIds = challenge.hintFoodIds;
    if (hintIds != null && hintIds.isNotEmpty) {
      final placeholders = List.filled(hintIds.length, '?').join(',');
      final stmt = db.rawDb.prepare('''
        SELECT id, name, category, source, calories,
               diet_tags, allergen_tags, tags_verified, is_single_ingredient
        FROM foods
        WHERE id IN ($placeholders);
      ''');
      try {
        final byId = <int, ({String name, String badge})>{};
        for (final r in stmt.select(hintIds)) {
          final fid = (r['id'] as num).toInt();
          final name = (r['name'] as String?) ?? '';
          final cat = (r['category'] as String?) ?? '';
          final cal = (r['calories'] as num?)?.toDouble() ?? 0.0;
          final isSingle = (r['is_single_ingredient'] as num?)?.toInt() ?? 0;
          final tagsVerified = (r['tags_verified'] as num?)?.toInt() ?? 0;
          if (isSingle != 1 ||
              !FoodCatalogTagger.isCompatible(
                dietTags: r['diet_tags'] as String?,
                allergenTags: r['allergen_tags'] as String?,
                tagsVerified: tagsVerified,
                dietType: normalizedDiet,
                userAllergies: normalizedAllergies,
              )) {
            continue;
          }
          final serving = WholeFoodHintClassifier.pickServingUnit(
            foodName: name,
            category: cat,
            caloriesPer100g: cal,
            kcalCap: kcalCap,
            units: unitsByFood[fid] ?? const [],
          );
          if (serving == null) continue;
          final k = hintServings['$fid'];
          final badge = k != null
              ? '$k x ${serving.name} (${(cal * serving.grams / 100.0 * k).round()} kcal)'
              : '${cal.round()} kcal / 100g';
          byId[fid] = (name: name, badge: badge);
        }
        final ordered = [
          for (final id in hintIds)
            if (byId[id] != null && byId[id]!.name.isNotEmpty) byId[id]!,
        ];
        if (ordered.isNotEmpty) return ordered;
      } finally {
        stmt.close();
      }
    }

    final String sql;
    final List<Object?> args;
    switch (challenge.type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        sql = '''
          SELECT id, name, category, source, calories,
                 diet_tags, allergen_tags, tags_verified, is_single_ingredient,
                 printf('%.0fg P / 100g', protein) AS badge
          FROM foods
          WHERE protein >= 12 AND is_single_ingredient = 1 AND tags_verified = 1
          ORDER BY protein DESC;
        ''';
        args = const [];
        break;
      case ChallengeType.fiberBuilder:
        sql = '''
          SELECT id, name, category, source, calories,
                 diet_tags, allergen_tags, tags_verified, is_single_ingredient,
                 printf('%.1fg Fiber', fiber) AS badge
          FROM foods
          WHERE fiber >= 4 AND is_single_ingredient = 1 AND tags_verified = 1
          ORDER BY fiber DESC;
        ''';
        args = const [];
        break;
      case ChallengeType.micronutrientFix:
        final parts = challenge.targetMetric.split(':');
        final nid = parts.length >= 2 ? (int.tryParse(parts[1]) ?? 1) : 1;
        if (!WholeFoodHintClassifier.isNutrientAllowedForDiet(
          nid,
          normalizedDiet,
        )) {
          return const [];
        }
        sql = '''
          SELECT f.id AS id, f.name AS name, f.category AS category, f.source AS source,
                 f.calories AS calories, f.diet_tags AS diet_tags,
                 f.allergen_tags AS allergen_tags, f.tags_verified AS tags_verified,
                 f.is_single_ingredient AS is_single_ingredient,
                 printf('%.1f %s/100g', fn.amount_per_100g, nd.unit) AS badge
          FROM food_nutrients fn
          INNER JOIN foods f ON f.id = fn.food_id
          INNER JOIN nutrient_definitions nd ON nd.id = fn.nutrient_id
          WHERE fn.nutrient_id = ? AND f.is_single_ingredient = 1 AND f.tags_verified = 1
          ORDER BY fn.amount_per_100g DESC;
        ''';
        args = [nid];
        break;
      case ChallengeType.produceBooster:
        sql = '''
          SELECT id, name, category, source, calories,
                 diet_tags, allergen_tags, tags_verified, is_single_ingredient,
                 'Whole Produce' AS badge
          FROM foods
          WHERE is_single_ingredient = 1 AND tags_verified = 1
            AND category IN ('Fruits & Produce', 'Vegetables')
          ORDER BY fiber DESC;
        ''';
        args = const [];
        break;
      default:
        return const [];
    }

    final stmt = db.rawDb.prepare(sql);
    try {
      final safeResults = <({String name, String badge})>[];
      for (final r in stmt.select(args)) {
        if (safeResults.length >= 3) break;
        final fid = (r['id'] as num).toInt();
        final name = (r['name'] as String?) ?? '';
        if (name.isEmpty) continue;
        final cat = (r['category'] as String?) ?? '';
        final cal = (r['calories'] as num?)?.toDouble() ?? 0.0;
        final tagsVerified = (r['tags_verified'] as num?)?.toInt() ?? 0;

        if (!FoodCatalogTagger.isCompatible(
          dietTags: r['diet_tags'] as String?,
          allergenTags: r['allergen_tags'] as String?,
          tagsVerified: tagsVerified,
          dietType: normalizedDiet,
          userAllergies: normalizedAllergies,
        )) {
          continue;
        }
        final serving = WholeFoodHintClassifier.pickServingUnit(
          foodName: name,
          category: cat,
          caloriesPer100g: cal,
          kcalCap: kcalCap,
          units: unitsByFood[fid] ?? const [],
        );
        if (serving == null) continue;

        safeResults.add((name: name, badge: (r['badge'] as String?) ?? ''));
      }
      return safeResults;
    } finally {
      stmt.close();
    }
  }

  static ({String dietType, Set<String> allergies, double? kcalTarget})
  _resolveProfileContext(
    AppDatabase db, {
    required String userId,
    String? dietType,
    Set<String>? userAllergies,
    double? dailyCalorieTargetKcal,
  }) {
    String? dbDiet;
    Set<String>? dbAllergies;
    double? dbKcal;

    if (dietType == null ||
        userAllergies == null ||
        dailyCalorieTargetKcal == null) {
      try {
        final effectiveUid = userId.isNotEmpty ? userId : db.currentUserId;
        final rows = db.rawDb.select(
          '''
          SELECT diet_type, allergies, custom_calories
          FROM user_profile
          WHERE user_id = ? OR (id = ? AND user_id = 'default_user')
          ORDER BY CASE WHEN user_id = ? THEN 0 ELSE 1 END
          LIMIT 1;
        ''',
          [effectiveUid, effectiveUid, effectiveUid],
        );
        if (rows.isNotEmpty) {
          final row = rows.first;
          dbDiet = row['diet_type'] as String?;
          dbAllergies = UserProfile.parseAllergies(row['allergies']);
          dbKcal = (row['custom_calories'] as num?)?.toDouble();
        }
      } catch (_) {
        // Minimal test DBs without user_profile fall back to safe defaults.
      }
    }

    final resolvedDiet = ChallengeTemplateSpec.normalizeDietType(
      dietType ?? dbDiet ?? 'standard',
    );
    final resolvedAllergies = (userAllergies ?? dbAllergies ?? const {})
        .map((a) => a.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toSet();
    final resolvedKcal = dailyCalorieTargetKcal ?? dbKcal;
    return (
      dietType: resolvedDiet,
      allergies: resolvedAllergies,
      kcalTarget: resolvedKcal,
    );
  }

  static Map<String, int> _parseHintServingsFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return const {};
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['hintServingsByFoodId'] is Map) {
        final map = decoded['hintServingsByFoodId'] as Map;
        return {
          for (final entry in map.entries)
            if (entry.value is num)
              entry.key.toString(): (entry.value as num).toInt(),
        };
      }
    } catch (e, st) {
      developer.log(
        'Failed to decode hintServingsByFoodId payload',
        name: 'WholeFoodHintService',
        error: e,
        stackTrace: st,
      );
    }
    return const {};
  }

  static List<_RawFoodCandidate> _buildCompatibleCandidates({
    required ResultSet rows,
    required Map<int, List<PortionUnitOption>> unitsByFood,
    required String normalizedDiet,
    required Set<String> userAllergies,
    required double kcalCap,
    required bool requireAuthoritativeSource,
    required String amountColumn,
  }) {
    final candidates = <_RawFoodCandidate>[];
    for (final r in rows) {
      final fid = (r['id'] as num).toInt();
      final name = (r['name'] as String?) ?? '';
      final cat = (r['category'] as String?) ?? '';
      final source = (r['source'] as String?) ?? '';
      if (requireAuthoritativeSource &&
          !authoritativeSources.contains(source)) {
        continue;
      }

      final dietTags = r['diet_tags'] as String?;
      final allergenTags = r['allergen_tags'] as String?;
      final tagsVerified = (r['tags_verified'] as num?)?.toInt() ?? 0;
      final isSingle = (r['is_single_ingredient'] as num?)?.toInt() ?? 0;

      if (!FoodCatalogTagger.isCompatible(
        dietTags: dietTags,
        allergenTags: allergenTags,
        tagsVerified: tagsVerified,
        dietType: normalizedDiet,
        userAllergies: userAllergies,
      )) {
        continue;
      }

      final cal100 = (r['calories'] as num?)?.toDouble() ?? 0.0;
      final prot100 = (r['protein'] as num?)?.toDouble() ?? 0.0;
      final amt100 = (r[amountColumn] as num?)?.toDouble() ?? 0.0;
      if (amt100 <= 0) continue;

      final serving = WholeFoodHintClassifier.pickServingUnit(
        foodName: name,
        category: cat,
        caloriesPer100g: cal100,
        kcalCap: kcalCap,
        units: unitsByFood[fid] ?? const [],
      );
      if (serving == null) continue;

      candidates.add(
        _RawFoodCandidate(
          foodId: fid,
          name: name,
          category: cat,
          source: source,
          caloriesPer100g: cal100,
          proteinPer100g: prot100,
          dietTags: dietTags,
          allergenTags: allergenTags,
          tagsVerified: tagsVerified,
          isSingleIngredient: isSingle,
          amountPer100g: amt100,
          servingUnitName: serving.name,
          servingGrams: serving.grams,
        ),
      );
    }
    return candidates;
  }

  static List<WholeFoodHint> _rankAndSelectDiverseHints({
    required List<_RawFoodCandidate> candidates,
    required double targetContribution,
    required double minMeaningfulContribution,
    required double kcalCap,
    required Set<int> recent30dFoodIds,
    required int seed,
    required bool isProteinGap,
  }) {
    final scored =
        <
          ({
            double score,
            _RawFoodCandidate food,
            int k,
            double kcal,
            double amt,
            String subgroup,
            String baseName,
          })
        >[];
    var maxDensity = 0.0;

    final eligible =
        <
          ({
            _RawFoodCandidate food,
            int k,
            double kcal,
            double amt,
            double density,
          })
        >[];
    for (final c in candidates) {
      final maxGrams = WholeFoodHintClassifier.classMaxGrams(
        c.name,
        c.category,
      );
      final amtPerServing = c.amountPer100g * (c.servingGrams / 100.0);
      final kcalPerServing = c.caloriesPer100g * (c.servingGrams / 100.0);
      if (amtPerServing <= 0) continue;

      final maxKByGrams = ((maxGrams + 0.01) / c.servingGrams).floor();
      final maxKByKcal = kcalPerServing > 0
          ? ((kcalCap + 0.01) / kcalPerServing).floor()
          : maxKByGrams;
      final maxAllowedK = math.min(maxKByGrams, maxKByKcal);
      if (maxAllowedK < 1) continue;

      final idealK = math.max(1, (targetContribution / amtPerServing).ceil());
      final k = math.min(idealK, maxAllowedK);
      if (amtPerServing * k < minMeaningfulContribution - 1e-6) continue;

      final density = kcalPerServing > 0
          ? (amtPerServing / kcalPerServing)
          : amtPerServing;
      if (density > maxDensity) maxDensity = density;
      eligible.add((
        food: c,
        k: k,
        kcal: kcalPerServing * k,
        amt: amtPerServing * k,
        density: density,
      ));
    }

    if (eligible.isEmpty) return const [];

    for (final item in eligible) {
      final c = item.food;
      final gapShare = (item.amt / targetContribution).clamp(0.0, 1.0);
      final normDensity = maxDensity > 0 ? (item.density / maxDensity) : 0.0;
      final isFamiliar = recent30dFoodIds.contains(c.foodId);
      final familiarityTerm = isFamiliar ? 1.0 : 0.0;
      final varietyTerm = isFamiliar ? 0.0 : 1.0;

      var s =
          0.5 * gapShare +
          0.2 * normDensity +
          0.2 * familiarityTerm +
          0.1 * varietyTerm;
      if (isFamiliar) s *= 1.3;
      if (c.source == 'ICMR-NIN IFCT 2017') s += 0.02;
      s += (fnv1a32FromParts([seed, c.foodId]) % 1000) / 1000000.0;

      scored.add((
        score: s,
        food: c,
        k: item.k,
        kcal: item.kcal,
        amt: item.amt,
        subgroup: WholeFoodHintClassifier.foodSubgroup(c.name, c.category),
        baseName: WholeFoodHintClassifier.baseFoodName(c.name),
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));

    final chosen = <WholeFoodHint>[];
    final seenSubgroups = <String>{};
    final seenBaseNames = <String>{};

    for (final item in scored) {
      if (chosen.length >= 3) break;
      if (seenBaseNames.contains(item.baseName)) continue;
      if (seenSubgroups.contains(item.subgroup)) continue;
      seenSubgroups.add(item.subgroup);
      seenBaseNames.add(item.baseName);
      chosen.add(
        WholeFoodHint(
          foodId: item.food.foodId,
          name: item.food.name,
          subgroup: item.subgroup,
          unitName: item.food.servingUnitName,
          servingGrams: item.food.servingGrams,
          servingsPerDay: item.k,
          kcalTotal: item.kcal,
          nutrientAmountTotal: item.amt,
          badge: isProteinGap
              ? '${item.amt.toStringAsFixed(0)}g P (${item.kcal.round()} kcal)'
              : '${item.k} x ${item.food.servingUnitName} (${item.kcal.round()} kcal)',
        ),
      );
    }
    return chosen;
  }
}
