import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/coaching_snapshot_builders.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';

/// Micronutrient and sodium query helpers for [CoachingDataAggregator].
class CoachingMicronutrientLoader {
  const CoachingMicronutrientLoader._();

  static List<NutrientDefRecord> loadNutrientDefinitions(AppDatabase db) {
    final stmt =
        db.rawDb.prepare('SELECT * FROM nutrient_definitions ORDER BY id ASC;');
    try {
      return stmt.select().map((r) {
        return NutrientDefRecord(
          id: (r['id'] as num).toInt(),
          slug: r['slug'] as String,
          displayName: r['display_name'] as String,
          category: r['category'] as String,
          unit: r['unit'] as String,
          rdaMale: (r['default_rda_male'] as num?)?.toDouble() ?? 0.0,
          rdaFemale: (r['default_rda_female'] as num?)?.toDouble() ?? 0.0,
          upperLimit: (r['upper_tolerable_limit'] as num?)?.toDouble(),
        );
      }).toList();
    } finally {
      stmt.dispose();
    }
  }

  static Map<String, ({double amountMg, double coveredKcal})>
      loadDailySodium21d(
    AppDatabase db,
    String uid,
    String start21Str,
    String endStr,
  ) {
    final stmt = db.rawDb.prepare('''
      SELECT fl.date AS d,
             SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt,
             SUM(fl.calories) AS cov
      FROM food_logs fl
      INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
      WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ? AND fn.nutrient_id = 4
      GROUP BY fl.date;
    ''');
    final out = <String, ({double amountMg, double coveredKcal})>{};
    try {
      for (final r in stmt.select([uid, start21Str, endStr])) {
        out[r['d'] as String] = (
          amountMg: (r['amt'] as num?)?.toDouble() ?? 0.0,
          coveredKcal: (r['cov'] as num?)?.toDouble() ?? 0.0,
        );
      }
    } finally {
      stmt.dispose();
    }
    return out;
  }

  static MicronutrientWindowSummary loadMicronutrientWindow({
    required AppDatabase db,
    required String uid,
    required String startStr,
    required String endStr,
    required int windowDays,
    required List<DailyNutritionRecord> days,
    required bool isMale,
    required List<NutrientDefRecord> definitions,
    required Map<int, double> customGoals,
    required double sodiumCeiling,
  }) {
    final intakeById = <int, ({double totalAmt, double covKcal})>{};
    final stmt = db.rawDb.prepare('''
      SELECT fn.nutrient_id AS nid,
             SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt,
             SUM(fl.calories) AS cov
      FROM food_logs fl
      INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
      WHERE fl.user_id = ? AND fl.deleted_at IS NULL AND fl.date >= ? AND fl.date <= ?
      GROUP BY fn.nutrient_id;
    ''');
    try {
      for (final r in stmt.select([uid, startStr, endStr])) {
        intakeById[(r['nid'] as num).toInt()] = (
          totalAmt: (r['amt'] as num?)?.toDouble() ?? 0.0,
          covKcal: (r['cov'] as num?)?.toDouble() ?? 0.0,
        );
      }
    } finally {
      stmt.dispose();
    }
    return CoachingSnapshotBuilders.buildMicronutrientWindow(
      windowDays: windowDays,
      days: days,
      isMale: isMale,
      definitions: definitions,
      intakeById: intakeById,
      customGoals: customGoals,
      sodiumCeiling: sodiumCeiling,
    );
  }
}
