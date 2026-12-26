import 'dart:math' as math;

import 'package:sique/data/local/dao/challenge_rule_evaluator.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/whole_food_hint_classifier.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/common.dart';

/// Outcome-first nutrient & whole-food hint serving evaluators plus
/// `day_completions` auto-marking helper.
class ChallengeNutrientEvaluator {
  const ChallengeNutrientEvaluator._();

  static ChallengeEvalResult evalNutrientGap(
    CommonDatabase db,
    WeeklyChallengeModel ch, {
    required Map<String, dynamic> payload,
    required String userId,
    required String startStr,
    required String endStr,
  }) {
    final parts = ch.targetMetric.split(':');
    final nid =
        (payload['nutrientId'] as num?)?.toInt() ??
        (parts.length >= 2 ? (int.tryParse(parts[1]) ?? 1) : 1);
    final secNid = (payload['secondaryNutrientId'] as num?)?.toInt();
    final threshold =
        (payload['rdaThreshold'] as num?)?.toDouble() ??
        (parts.length >= 3 ? (double.tryParse(parts[2]) ?? 10.0) : 10.0);

    final isAdditivePair =
        secNid != null &&
        ChallengeCatalogDefinitions.fishOnlyNutrientIds.containsAll({
          nid,
          secNid,
        });

    final dailyNutrient = <String, double>{};
    final stmt = isAdditivePair
        ? db.prepare('''
            SELECT fl.date AS date,
                   SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt
            FROM food_logs fl
            INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?
              AND fn.nutrient_id IN (?, ?)
            GROUP BY fl.date;
          ''')
        : db.prepare('''
            SELECT fl.date AS date,
                   SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt
            FROM food_logs fl
            INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?
              AND fn.nutrient_id = ?
            GROUP BY fl.date;
          ''');
    try {
      final args = isAdditivePair
          ? [userId, startStr, endStr, nid, secNid]
          : [userId, startStr, endStr, nid];
      for (final row in stmt.select(args)) {
        final d = row['date'] as String;
        dailyNutrient[d] = (row['amt'] as num?)?.toDouble() ?? 0.0;
      }
    } finally {
      stmt.close();
    }

    final hintHitDates = findHintServingHitDates(
      db,
      ch,
      payload: payload,
      userId: userId,
      startStr: startStr,
      endStr: endStr,
    );

    final allDates = <String>{...dailyNutrient.keys, ...hintHitDates}
      ..removeWhere((d) => d.isEmpty);
    final sorted = allDates.toList()..sort();
    final hits = <(String, double)>[];
    for (final d in sorted) {
      final amt = dailyNutrient[d] ?? 0.0;
      final rdaMet = amt >= threshold - 1e-6;
      final hintMet = hintHitDates.contains(d);
      if (rdaMet || hintMet) {
        hits.add((d, amt > 0 ? amt : 1.0));
      }
    }
    return ChallengeEvalResult(
      currentValue: hits.length.toDouble(),
      hitDates: hits,
    );
  }

  static ChallengeEvalResult evalProteinFoodGap(
    CommonDatabase db,
    WeeklyChallengeModel ch, {
    required Map<String, dynamic> payload,
    required String userId,
    required String startStr,
    required String endStr,
    required double proteinTargetG,
  }) {
    final floorG =
        (payload['proteinFloorG'] as num?)?.toDouble() ??
        (proteinTargetG * 0.85);
    final dailyProtein = <String, double>{};
    final stmt = db.prepare('''
      SELECT date, SUM(protein) AS prot
      FROM food_logs
      WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
      GROUP BY date;
    ''');
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        dailyProtein[r['date'] as String] =
            (r['prot'] as num?)?.toDouble() ?? 0.0;
      }
    } finally {
      stmt.close();
    }

    final hintHitDates = findHintServingHitDates(
      db,
      ch,
      payload: payload,
      userId: userId,
      startStr: startStr,
      endStr: endStr,
    );

    final allDates = <String>{...dailyProtein.keys, ...hintHitDates};
    final sorted = allDates.toList()..sort();
    final hits = <(String, double)>[];
    for (final d in sorted) {
      final p = dailyProtein[d] ?? 0.0;
      if (p >= floorG - 1e-6 || hintHitDates.contains(d)) {
        hits.add((d, p > 0 ? p : 1.0));
      }
    }
    return ChallengeEvalResult(
      currentValue: hits.length.toDouble(),
      hitDates: hits,
    );
  }

  static Set<String> findHintServingHitDates(
    CommonDatabase db,
    WeeklyChallengeModel ch, {
    required Map<String, dynamic> payload,
    required String userId,
    required String startStr,
    required String endStr,
  }) {
    final requiredByFoodId = <int, int>{};
    final rawMap = payload['hintServingsByFoodId'];
    if (rawMap is Map) {
      for (final entry in rawMap.entries) {
        final fid = int.tryParse(entry.key.toString());
        final val = entry.value is num ? (entry.value as num).toInt() : null;
        if (fid != null && val != null && val > 0) {
          requiredByFoodId[fid] = val;
        }
      }
    }
    final payloadHintIds = payload['hintFoodIds'];
    if (payloadHintIds is List) {
      for (final item in payloadHintIds) {
        if (item is num) {
          requiredByFoodId.putIfAbsent(item.toInt(), () => 1);
        }
      }
    }
    if (ch.hintFoodIds != null) {
      for (final fid in ch.hintFoodIds!) {
        requiredByFoodId.putIfAbsent(fid, () => 1);
      }
    }
    if (requiredByFoodId.isEmpty) return const {};

    final hintIds = requiredByFoodId.keys.toList();
    final placeholders = List.filled(hintIds.length, '?').join(',');
    final servingGramsByFood = _resolveHintServingGramsByFood(db, hintIds);

    final stmt = db.prepare('''
      SELECT date, food_id, serving_quantity, unit_name, gram_weight
      FROM food_logs
      WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        AND food_id IN ($placeholders);
    ''');
    final servingsByDateFood = <String, Map<int, double>>{};
    try {
      for (final r in stmt.select([userId, startStr, endStr, ...hintIds])) {
        final d = r['date'] as String;
        final fid = (r['food_id'] as num).toInt();
        final qty = (r['serving_quantity'] as num?)?.toDouble() ?? 1.0;
        final unit = ((r['unit_name'] as String?) ?? '').trim().toLowerCase();
        final grams = (r['gram_weight'] as num?)?.toDouble() ?? 0.0;
        final isGramUnit = unit == 'g' || unit.startsWith('gram');
        final isSpoonUnit =
            unit == 'tsp' ||
            unit.contains('teaspoon') ||
            unit == 'tbsp' ||
            unit.contains('tablespoon');
        final expGrams = servingGramsByFood[fid] ?? 100.0;
        final effServings =
            (isGramUnit || (isSpoonUnit && grams > 0 && expGrams > 0))
            ? (grams / math.max(1.0, expGrams))
            : math.max(0.0, qty);
        final byFood = servingsByDateFood.putIfAbsent(d, () => {});
        byFood[fid] = (byFood[fid] ?? 0.0) + effServings;
      }
    } finally {
      stmt.close();
    }

    final hitDates = <String>{};
    for (final entry in servingsByDateFood.entries) {
      for (final foodEntry in entry.value.entries) {
        final req = requiredByFoodId[foodEntry.key] ?? 1;
        if (foodEntry.value >= req - 1e-6) {
          hitDates.add(entry.key);
          break;
        }
      }
    }
    return hitDates;
  }

  static Map<int, double> _resolveHintServingGramsByFood(
    CommonDatabase db,
    List<int> foodIds,
  ) {
    final result = <int, double>{};
    if (foodIds.isEmpty) return result;
    final hasFoods = db
        .select(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
        )
        .isNotEmpty;
    final hasUnits = db
        .select(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'portion_units' LIMIT 1;",
        )
        .isNotEmpty;
    if (!hasUnits) return result;

    final placeholders = List.filled(foodIds.length, '?').join(',');
    final unitsByFood = <int, List<PortionUnitOption>>{};
    final uStmt = db.prepare('''
      SELECT food_id, unit_name, gram_weight, is_default
      FROM portion_units
      WHERE food_id IN ($placeholders) AND gram_weight >= 10.0
      ORDER BY is_default DESC, gram_weight DESC;
    ''');
    try {
      for (final r in uStmt.select(foodIds)) {
        final fid = (r['food_id'] as num).toInt();
        final g = (r['gram_weight'] as num).toDouble();
        result.putIfAbsent(fid, () => g);
        unitsByFood.putIfAbsent(fid, () => []).add((
          name: (r['unit_name'] as String?) ?? 'serving',
          grams: g,
          isDef: (r['is_default'] as num?)?.toInt() == 1,
        ));
      }
    } finally {
      uStmt.close();
    }

    if (hasFoods) {
      final fStmt = db.prepare('''
        SELECT id, name, category, calories FROM foods WHERE id IN ($placeholders);
      ''');
      try {
        for (final r in fStmt.select(foodIds)) {
          final fid = (r['id'] as num).toInt();
          final picked = WholeFoodHintClassifier.pickServingUnit(
            foodName: (r['name'] as String?) ?? '',
            category: (r['category'] as String?) ?? '',
            caloriesPer100g: (r['calories'] as num?)?.toDouble() ?? 0.0,
            kcalCap: 250.0,
            units: unitsByFood[fid] ?? const [],
          );
          if (picked != null) {
            result[fid] = picked.grams;
          }
        }
      } finally {
        fStmt.close();
      }
    }
    return result;
  }

  /// Writes `day_completions[uid, date] = 1` for each date in [dates] and returns
  /// true if any row was inserted or changed from non-1.
  static bool markDayCompletions(
    CommonDatabase db,
    String uid,
    List<String> dates, {
    DateTime? referenceDate,
  }) {
    final nowIso = (referenceDate ?? DateTime.now()).toUtc().toIso8601String();
    final checkStmt = db.prepare('''
      SELECT is_complete FROM day_completions
      WHERE user_id = ? AND date = ? LIMIT 1;
    ''');
    final upsertStmt = db.prepare('''
      INSERT INTO day_completions (user_id, date, is_complete, updated_at)
      VALUES (?, ?, 1, ?)
      ON CONFLICT(user_id, date) DO UPDATE SET
        is_complete = 1,
        updated_at = excluded.updated_at;
    ''');
    var changed = false;
    try {
      for (final d in dates) {
        final existing = checkStmt.select([uid, d]);
        final alreadyComplete =
            existing.isNotEmpty &&
            (existing.first['is_complete'] as num).toInt() == 1;
        if (!alreadyComplete) {
          upsertStmt.execute([uid, d, nowIso]);
          changed = true;
        }
      }
    } finally {
      checkStmt.close();
      upsertStmt.close();
    }
    return changed;
  }
}
