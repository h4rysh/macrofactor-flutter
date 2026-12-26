import 'dart:math' as math;

import 'package:sique/data/local/dao/challenge_rule_evaluator.dart';
import 'package:sique/domain/algorithms/whole_food_hint_classifier.dart';
import 'package:sqlite3/common.dart';

/// Produce, vegetable, and fruit variety/novelty evaluators for challenges.
class ChallengeProduceEvaluator {
  const ChallengeProduceEvaluator._();

  static const List<String> _fruitTokens = [
    'custard apple',
    'sitaphal',
    'indian gooseberry',
    'sweet lime',
    'tender coconut',
    'dragon fruit',
    'amla',
    'apple',
    'avocado',
    'banana',
    'chikoo',
    'sapodilla',
    'sapota',
    'dates',
    'khajoor',
    'guava',
    'amrood',
    'mango',
    'muskmelon',
    'orange',
    'santra',
    'papaya',
    'pineapple',
    'pomegranate',
    'anar',
    'strawberr',
    'blueberr',
    'berry',
    'mosambi',
    'watermelon',
    'tarbooz',
    'grape',
    'kiwi',
    'pear',
    'peach',
    'plum',
    'lychee',
    'litchi',
    'jamun',
    'anjeer',
    'fruit',
  ];

  static const List<String> _vegetableTokens = [
    'amaranth',
    'chaulai',
    'keerai',
    'beetroot',
    'broccoli',
    'cabbage',
    'capsicum',
    'bell pepper',
    'carrot',
    'gajar',
    'cauliflower',
    'cucumber',
    'drumstick',
    'green peas',
    'matar',
    'onion',
    'potato',
    'spinach',
    'palak',
    'sweet potato',
    'tomato',
    'bhindi',
    'lauki',
    'methi',
    'karela',
    'edamame',
    'zucchini',
    'eggplant',
    'brinjal',
    'baingan',
    'gourd',
    'beans',
    'lettuce',
    'kale',
    'mushroom',
    'radish',
    'turnip',
    'okra',
    'peas',
    'salad',
    'sabzi',
    'vegetable',
  ];

  static bool _hasFoodsTable(CommonDatabase db) => db
      .select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
      )
      .isNotEmpty;

  static List<(String, double)> evalProduceDays(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required double minServings,
  }) {
    final sql = _hasFoodsTable(db)
        ? '''
            SELECT fl.date, fl.food_name, fl.serving_quantity, fl.unit_name,
                   fl.gram_weight, f.category AS food_category
            FROM food_logs fl
            LEFT JOIN foods f ON f.id = fl.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?;
          '''
        : '''
            SELECT date, food_name, serving_quantity, unit_name,
                   gram_weight, NULL AS food_category
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?;
          ''';
    final servingsByDate = <String, double>{};
    final stmt = db.prepare(sql);
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final name = (r['food_name'] as String?) ?? '';
        final cat = r['food_category'] as String?;
        if (!isProduce(name, cat)) continue;
        final d = r['date'] as String;
        final qty = (r['serving_quantity'] as num?)?.toDouble() ?? 1.0;
        final unit = ((r['unit_name'] as String?) ?? '').trim().toLowerCase();
        final grams = (r['gram_weight'] as num?)?.toDouble() ?? 100.0;
        final servings = (unit == 'g' || unit.startsWith('gram'))
            ? math.max(1.0, grams / 100.0)
            : (qty > 0 ? qty : 1.0);
        servingsByDate[d] = (servingsByDate[d] ?? 0.0) + servings;
      }
    } finally {
      stmt.close();
    }
    final sorted = servingsByDate.keys.toList()..sort();
    return [
      for (final d in sorted)
        if (servingsByDate[d]! >= minServings - 1e-6) (d, servingsByDate[d]!),
    ];
  }

  static ChallengeEvalResult evalDistinctProduce(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required bool wantVegetables,
  }) {
    final sql = _hasFoodsTable(db)
        ? '''
            SELECT fl.date, fl.food_name, f.category AS food_category
            FROM food_logs fl
            LEFT JOIN foods f ON f.id = fl.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?
            ORDER BY fl.date ASC;
          '''
        : '''
            SELECT date, food_name, NULL AS food_category
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            ORDER BY date ASC;
          ''';
    final distinctNames = <String>{};
    final dateHitCounts = <String, int>{};
    final stmt = db.prepare(sql);
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final name = (r['food_name'] as String?) ?? '';
        final cat = r['food_category'] as String?;
        final matches = wantVegetables
            ? isVegetable(name, cat)
            : isFruit(name, cat);
        if (!matches) continue;
        final d = r['date'] as String;
        final key = normalizedBaseName(name);
        if (key.isNotEmpty) distinctNames.add(key);
        dateHitCounts[d] = (dateHitCounts[d] ?? 0) + 1;
      }
    } finally {
      stmt.close();
    }
    final sortedDates = dateHitCounts.keys.toList()..sort();
    return ChallengeEvalResult(
      currentValue: distinctNames.length.toDouble(),
      hitDates: [
        for (final d in sortedDates) (d, dateHitCounts[d]!.toDouble()),
      ],
      isAggregateValue: true,
    );
  }

  static List<(String, double)> evalRainbowProduceDay(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required int minDistinct,
  }) {
    final sql = _hasFoodsTable(db)
        ? '''
            SELECT fl.date, fl.food_name, f.category AS food_category
            FROM food_logs fl
            LEFT JOIN foods f ON f.id = fl.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?;
          '''
        : '''
            SELECT date, food_name, NULL AS food_category
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?;
          ''';
    final byDate = <String, Set<String>>{};
    final stmt = db.prepare(sql);
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final name = (r['food_name'] as String?) ?? '';
        final cat = r['food_category'] as String?;
        if (!isProduce(name, cat)) continue;
        final d = r['date'] as String;
        final key = normalizedBaseName(name);
        if (key.isNotEmpty) {
          byDate.putIfAbsent(d, () => <String>{}).add(key);
        }
      }
    } finally {
      stmt.close();
    }
    final sorted = byDate.keys.toList()..sort();
    return [
      for (final d in sorted)
        if (byDate[d]!.length >= minDistinct) (d, byDate[d]!.length.toDouble()),
    ];
  }

  static List<(String, double)> evalNovelVegetableDay(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
  }) {
    final startDate = DateTime.tryParse(startStr);
    if (startDate == null) return const [];
    final lookbackStart = ChallengeRuleEvaluator.fmtDate(
      startDate.subtract(const Duration(days: 30)),
    );
    final sql = _hasFoodsTable(db)
        ? '''
            SELECT fl.date, fl.food_id, fl.food_name, f.category AS food_category
            FROM food_logs fl
            LEFT JOIN foods f ON f.id = fl.food_id
            WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?
            ORDER BY fl.date ASC;
          '''
        : '''
            SELECT date, food_id, food_name, NULL AS food_category
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            ORDER BY date ASC;
          ''';
    final priorFoodIds = <int>{};
    final priorNames = <String>{};
    final hitDates = <String, double>{};
    final stmt = db.prepare(sql);
    try {
      for (final r in stmt.select([userId, lookbackStart, endStr])) {
        final d = r['date'] as String;
        final fid = (r['food_id'] as num).toInt();
        final name = (r['food_name'] as String?) ?? '';
        final cat = r['food_category'] as String?;
        if (!isVegetable(name, cat)) continue;
        final key = normalizedBaseName(name);
        if (d.compareTo(startStr) < 0) {
          priorFoodIds.add(fid);
          if (key.isNotEmpty) priorNames.add(key);
        } else {
          final isNovel =
              !priorFoodIds.contains(fid) && !priorNames.contains(key);
          if (isNovel) {
            hitDates[d] = (hitDates[d] ?? 0.0) + 1.0;
          }
        }
      }
    } finally {
      stmt.close();
    }
    final sorted = hitDates.keys.toList()..sort();
    return [for (final d in sorted) (d, hitDates[d]!)];
  }

  static bool isFruit(String foodName, String? category) {
    final nl = foodName.toLowerCase();
    final cl = (category ?? '').trim().toLowerCase();
    if (cl == 'vegetables') return false;
    if (nl.contains('eggplant') || nl.contains('egg fruit')) return false;
    for (final tok in _fruitTokens) {
      if (nl.contains(tok)) return true;
    }
    return false;
  }

  static bool isVegetable(String foodName, String? category) {
    final nl = foodName.toLowerCase();
    final cl = (category ?? '').trim().toLowerCase();
    if (cl == 'vegetables') return true;
    if (isFruit(foodName, category)) return false;
    for (final tok in _vegetableTokens) {
      if (nl.contains(tok)) return true;
    }
    return false;
  }

  static bool isProduce(String foodName, String? category) {
    final cl = (category ?? '').trim().toLowerCase();
    if (cl == 'fruits & produce' || cl == 'vegetables') return true;
    if (isFruit(foodName, category) || isVegetable(foodName, category)) {
      return true;
    }
    return foodName.toLowerCase().contains('raita');
  }

  static String normalizedBaseName(String name) =>
      WholeFoodHintClassifier.baseFoodName(name).replaceAll(')', '').trim();
}
