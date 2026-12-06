import 'dart:io';

import 'package:sique/domain/nutrition/food_catalog_tagger.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final dbFile = File('assets/database/foods_master.db');
  if (!dbFile.existsSync()) {
    stderr.writeln('Error: assets/database/foods_master.db not found.');
    exitCode = 1;
    return;
  }

  final db = sqlite3.open(dbFile.path);
  try {
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('BEGIN TRANSACTION;');
    try {
      _ensureTagColumns(db);
      _normalizeExistingReferenceCategories(db);
      _seedMissingReferenceFoods(db);
      _classifyAllFoods(db);
      db.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');");
      db.execute('COMMIT;');
    } catch (e) {
      db.execute('ROLLBACK;');
      rethrow;
    }

    _printAuditCounts(db);
    _writeGroundTruthCsv(
      db,
      File('test/fixtures/food_catalog_ground_truth.csv'),
    );
  } finally {
    db.dispose();
  }
}

void _ensureTagColumns(Database db) {
  final cols = db
      .select("PRAGMA table_info('foods');")
      .map((r) => (r['name'] as String).toLowerCase())
      .toSet();

  if (!cols.contains('diet_tags')) {
    db.execute('ALTER TABLE foods ADD COLUMN diet_tags TEXT;');
  }
  if (!cols.contains('allergen_tags')) {
    db.execute('ALTER TABLE foods ADD COLUMN allergen_tags TEXT;');
  }
  if (!cols.contains('tags_verified')) {
    db.execute(
      'ALTER TABLE foods ADD COLUMN tags_verified INTEGER NOT NULL DEFAULT 0;',
    );
  }
  if (!cols.contains('is_single_ingredient')) {
    db.execute(
      'ALTER TABLE foods ADD COLUMN is_single_ingredient INTEGER NOT NULL DEFAULT 0;',
    );
  }
}

void _normalizeExistingReferenceCategories(Database db) {
  // Move Boiled Egg Whole (Large) & Egg White Boiled (Large) from
  // 'Meat & Poultry' to 'Dairy & Eggs' so egg prescriptions & whole-food
  // category queries find them under Dairy & Eggs.
  db.execute('''
    UPDATE foods
    SET category = 'Dairy & Eggs'
    WHERE id IN (98, 99)
      AND source = 'ICMR-NIN IFCT 2017'
      AND category = 'Meat & Poultry';
  ''');
}

void _seedMissingReferenceFoods(Database db) {
  final seeds = <_ReferenceFoodSeed>[
    const _ReferenceFoodSeed(
      id: 8158,
      uuid: 'icmr-ifct-2017-whole-ragi-raw',
      name: 'Whole Ragi / Finger Millet (Raw)',
      category: 'Millets & Grains',
      region: 'Pan-Indian',
      calories: 320.7,
      protein: 7.2,
      carbs: 66.8,
      fat: 1.9,
      fiber: 11.2,
      iconSvg: 'grain',
      source: 'ICMR-NIN IFCT 2017',
      aliases: 'ragi nachni finger millet whole grain flour calcium',
      portions: [
        ('100g Serving', 100.0, 1),
        ('1/2 Cup Dry (80g)', 80.0, 0),
        ('2 Tbsp Flour (30g)', 30.0, 0),
        ('Grams', 1.0, 0),
      ],
      nutrientsPer100g: {
        1: 4.6, // iron (mg)
        2: 364.0, // calcium (mg)
        3: 443.0, // potassium (mg)
        4: 4.8, // sodium (mg)
        8: 146.0, // magnesium (mg)
        9: 2.5, // zinc (mg)
        10: 34.7, // folate (mcg)
        12: 0.1, // vitamin_e (mg)
        14: 0.37, // vitamin_b1 (mg)
        15: 0.17, // vitamin_b2 (mg)
        16: 1.34, // vitamin_b3 (mg)
        17: 0.29, // vitamin_b5 (mg)
        18: 0.05, // vitamin_b6 (mg)
        19: 4.0, // biotin (mcg)
        21: 210.0, // phosphorus (mg)
        22: 0.47, // copper (mg)
        23: 3.19, // manganese (mg)
        24: 10.0, // selenium (mcg)
        27: 0.04, // omega3_ala (g)
        30: 0.45, // omega6_la (g)
        31: 0.33, // saturated_fat (g)
        33: 0.67, // leucine (g)
        34: 0.29, // isoleucine (g)
        35: 0.43, // valine (g)
        36: 0.21, // lysine (g)
      },
    ),
    const _ReferenceFoodSeed(
      id: 8159,
      uuid: 'icmr-ifct-2017-indian-oil-sardine',
      name: 'Indian Oil Sardine (Raw / Steamed)',
      category: 'Seafood & Fish',
      region: 'Coastal India',
      calories: 152.0,
      protein: 19.6,
      carbs: 0.0,
      fat: 7.9,
      fiber: 0.0,
      iconSvg: 'meat',
      source: 'ICMR-NIN IFCT 2017',
      aliases: 'sardine mathi tarli pedvey chala fish omega 3',
      portions: [
        ('100g Serving', 100.0, 1),
        ('1 Medium Fish (80g)', 80.0, 0),
        ('2 Pieces (150g)', 150.0, 0),
        ('Grams', 1.0, 0),
      ],
      nutrientsPer100g: {
        1: 2.1, // iron (mg)
        2: 180.0, // calcium (mg)
        3: 340.0, // potassium (mg)
        4: 65.0, // sodium (mg)
        6: 270.0, // vitamin_d (IU)
        7: 8.9, // vitamin_b12 (mcg)
        8: 35.0, // magnesium (mg)
        9: 1.3, // zinc (mg)
        10: 10.0, // folate (mcg)
        11: 32.0, // vitamin_a (mcg)
        12: 1.5, // vitamin_e (mg)
        14: 0.06, // vitamin_b1 (mg)
        15: 0.22, // vitamin_b2 (mg)
        16: 5.2, // vitamin_b3 (mg)
        17: 0.64, // vitamin_b5 (mg)
        18: 0.32, // vitamin_b6 (mg)
        20: 75.0, // choline (mg)
        21: 260.0, // phosphorus (mg)
        22: 0.18, // copper (mg)
        24: 36.5, // selenium (mcg)
        28: 650.0, // omega3_epa (mg)
        29: 850.0, // omega3_dha (mg)
        31: 2.4, // saturated_fat (g)
        32: 65.0, // cholesterol (mg)
        33: 1.58, // leucine (g)
        34: 0.90, // isoleucine (g)
        35: 1.01, // valine (g)
        36: 1.78, // lysine (g)
      },
    ),
    const _ReferenceFoodSeed(
      id: 8160,
      uuid: 'icmr-ifct-2017-indian-mackerel',
      name: 'Indian Mackerel (Bangda, Raw / Steamed)',
      category: 'Seafood & Fish',
      region: 'Coastal India',
      calories: 167.0,
      protein: 19.0,
      carbs: 0.0,
      fat: 9.8,
      fiber: 0.0,
      iconSvg: 'meat',
      source: 'ICMR-NIN IFCT 2017',
      aliases: 'mackerel bangda ayila bangude fish omega 3',
      portions: [
        ('100g Serving', 100.0, 1),
        ('1 Medium Fish (100g)', 100.0, 0),
        ('1 Fillet (120g)', 120.0, 0),
        ('Grams', 1.0, 0),
      ],
      nutrientsPer100g: {
        1: 1.6, // iron (mg)
        2: 45.0, // calcium (mg)
        3: 320.0, // potassium (mg)
        4: 78.0, // sodium (mg)
        6: 360.0, // vitamin_d (IU)
        7: 9.2, // vitamin_b12 (mcg)
        8: 60.0, // magnesium (mg)
        9: 0.7, // zinc (mg)
        11: 45.0, // vitamin_a (mcg)
        12: 1.5, // vitamin_e (mg)
        14: 0.14, // vitamin_b1 (mg)
        15: 0.31, // vitamin_b2 (mg)
        16: 8.2, // vitamin_b3 (mg)
        17: 0.85, // vitamin_b5 (mg)
        18: 0.42, // vitamin_b6 (mg)
        20: 65.0, // choline (mg)
        21: 240.0, // phosphorus (mg)
        22: 0.12, // copper (mg)
        24: 44.0, // selenium (mcg)
        28: 720.0, // omega3_epa (mg)
        29: 1100.0, // omega3_dha (mg)
        31: 2.9, // saturated_fat (g)
        32: 68.0, // cholesterol (mg)
        33: 1.54, // leucine (g)
        34: 0.88, // isoleucine (g)
        35: 0.98, // valine (g)
        36: 1.74, // lysine (g)
      },
    ),
    const _ReferenceFoodSeed(
      id: 8161,
      uuid: 'icmr-ifct-2017-cane-jaggery',
      name: 'Cane Jaggery (Gur / Vellam)',
      category: 'Raw Staples & Legumes',
      region: 'Pan-Indian',
      calories: 353.0,
      protein: 0.4,
      carbs: 85.0,
      fat: 0.1,
      fiber: 0.0,
      iconSvg: 'grain',
      source: 'ICMR-NIN IFCT 2017',
      aliases: 'gur jaggery vellam bella gud sugarcane iron',
      portions: [
        ('1 Tbsp (15g)', 15.0, 1),
        ('100g Serving', 100.0, 0),
        ('1 Cube / Piece (20g)', 20.0, 0),
        ('Grams', 1.0, 0),
      ],
      nutrientsPer100g: {
        1: 4.6, // iron (mg)
        2: 80.0, // calcium (mg)
        3: 1050.0, // potassium (mg)
        4: 30.0, // sodium (mg)
        8: 85.0, // magnesium (mg)
        9: 0.25, // zinc (mg)
        21: 40.0, // phosphorus (mg)
        22: 0.30, // copper (mg)
        23: 0.52, // manganese (mg)
      },
    ),
  ];

  final insertFoodStmt = db.prepare('''
    INSERT OR IGNORE INTO foods (
      id, uuid, name, category, region,
      calories, protein, carbs, fat, fiber,
      icon_svg, source, aliases, is_verified
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1);
  ''');
  final insertPortionStmt = db.prepare('''
    INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default)
    VALUES (?, ?, ?, ?);
  ''');
  final insertNutrientStmt = db.prepare('''
    INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
    VALUES (?, ?, ?);
  ''');

  try {
    for (final seed in seeds) {
      insertFoodStmt.execute([
        seed.id,
        seed.uuid,
        seed.name,
        seed.category,
        seed.region,
        seed.calories,
        seed.protein,
        seed.carbs,
        seed.fat,
        seed.fiber,
        seed.iconSvg,
        seed.source,
        seed.aliases,
      ]);

      final existingPortions = (db.select(
        'SELECT COUNT(*) AS cnt FROM portion_units WHERE food_id = ?;',
        [seed.id],
      ).first['cnt'] as num)
          .toInt();
      if (existingPortions == 0) {
        for (final portion in seed.portions) {
          insertPortionStmt.execute([
            seed.id,
            portion.$1,
            portion.$2,
            portion.$3,
          ]);
        }
      }

      for (final entry in seed.nutrientsPer100g.entries) {
        insertNutrientStmt.execute([seed.id, entry.key, entry.value]);
      }
    }
  } finally {
    insertFoodStmt.dispose();
    insertPortionStmt.dispose();
    insertNutrientStmt.dispose();
  }
}

void _classifyAllFoods(Database db) {
  final rows = db.select(
    'SELECT id, name, aliases, category, source FROM foods ORDER BY id;',
  );
  final updateStmt = db.prepare('''
    UPDATE foods
    SET diet_tags = ?,
        allergen_tags = ?,
        tags_verified = ?,
        is_single_ingredient = ?
    WHERE id = ?;
  ''');

  try {
    for (final row in rows) {
      final id = row['id'] as int;
      final res = FoodCatalogTagger.classify(
        name: row['name'] as String,
        aliases: row['aliases'] as String? ?? '',
        category: row['category'] as String,
        source: row['source'] as String,
      );
      updateStmt.execute([
        res.dietTags,
        res.allergenTags,
        res.tagsVerified,
        res.isSingleIngredient,
        id,
      ]);
    }
  } finally {
    updateStmt.dispose();
  }
}

void _printAuditCounts(Database db) {
  final total =
      (db.select('SELECT COUNT(*) AS cnt FROM foods;').first['cnt'] as num)
          .toInt();
  final verified = (db
          .select('SELECT COUNT(*) AS cnt FROM foods WHERE tags_verified = 1;')
          .first['cnt'] as num)
      .toInt();
  final singleIngredient = (db
          .select(
            'SELECT COUNT(*) AS cnt FROM foods WHERE is_single_ingredient = 1;',
          )
          .first['cnt'] as num)
      .toInt();
  final unknown = (db
          .select('SELECT COUNT(*) AS cnt FROM foods WHERE tags_verified = 0;')
          .first['cnt'] as num)
      .toInt();

  stdout.writeln('=== foods_master.db Tagging Audit ===');
  stdout.writeln('Total rows:            $total');
  stdout.writeln('Verified (tags=1):     $verified');
  stdout.writeln('Single-ingredient (=1): $singleIngredient');
  stdout.writeln('Unknown (NULL / =0):   $unknown');
}

void _writeGroundTruthCsv(Database db, File outFile) {
  if (!outFile.parent.existsSync()) {
    outFile.parent.createSync(recursive: true);
  }

  final rows = <_CsvCandidate>[];
  final seenFoodIds = <int>{};

  void addFromQuery(
    String bucket,
    String sql, [
    List<Object?> params = const [],
  ]) {
    for (final r in db.select(sql, params)) {
      final id = r['id'] as int;
      if (seenFoodIds.add(id)) {
        rows.add(
          _CsvCandidate(
            foodId: id,
            name: r['name'] as String,
            aliases: r['aliases'] as String? ?? '',
            category: r['category'] as String,
            source: r['source'] as String,
            dietTags: r['diet_tags'] as String?,
            allergenTags: r['allergen_tags'] as String?,
            tagsVerified: r['tags_verified'] as int,
            isSingleIngredient: r['is_single_ingredient'] as int,
            bucket: bucket,
          ),
        );
      }
    }
  }

  // 1. Seeded & core reference whole foods
  addFromQuery(
    'seeded_reference',
    'SELECT * FROM foods WHERE id IN (98, 99, 5251, 5252, 5839, 5840, 5853, 8158, 8159, 8160, 8161) ORDER BY id;',
  );
  addFromQuery(
    'single_ingredient_ifct',
    "SELECT * FROM foods WHERE source = 'ICMR-NIN IFCT 2017' AND is_single_ingredient = 1 ORDER BY id LIMIT 24;",
  );
  addFromQuery(
    'single_ingredient_usda',
    "SELECT * FROM foods WHERE source = 'ICMR_NIN_USDA' AND is_single_ingredient = 1 AND name LIKE '%(Standard 100g)%' ORDER BY id LIMIT 28;",
  );

  // 2. False friends & negations in DB
  addFromQuery(
    'false_friend_db',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%eggplant%' OR LOWER(name) LIKE '%almond milk%' OR LOWER(name) LIKE '%soy milk%' OR LOWER(name) LIKE '%butter fruit%' OR LOWER(name) LIKE '%coconut meat%' OR LOWER(name) LIKE '%soya%' ORDER BY id LIMIT 14;",
  );

  // 3. Required composite groups
  addFromQuery(
    'composite_poha',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%poha%' ORDER BY id LIMIT 8;",
  );
  addFromQuery(
    'composite_kurma',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%kurma%' OR LOWER(name) LIKE '%korma%' ORDER BY id LIMIT 8;",
  );
  addFromQuery(
    'composite_biryani',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%biryani%' ORDER BY id LIMIT 10;",
  );
  addFromQuery(
    'composite_naan',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%naan%' ORDER BY id LIMIT 8;",
  );
  addFromQuery(
    'composite_cakes',
    "SELECT * FROM foods WHERE LOWER(name) LIKE '%cake%' ORDER BY id LIMIT 8;",
  );
  addFromQuery(
    'composite_dals_ghee',
    "SELECT * FROM foods WHERE category = 'Dals & Lentils' AND (LOWER(name) LIKE '%ghee%' OR LOWER(name) LIKE '%makhani%' OR LOWER(name) LIKE '%tadka%' OR LOWER(name) LIKE '%butter%') ORDER BY id LIMIT 14;",
  );

  // 4. Verified non-single-ingredient items (dairy, oils, rotis, rice, idli)
  addFromQuery(
    'verified_cooked_or_fat',
    'SELECT * FROM foods WHERE tags_verified = 1 AND is_single_ingredient = 0 ORDER BY id LIMIT 16;',
  );

  // 5. Synthetic false-friend & edge cases (food_id = 0)
  final syntheticEdges = [
    (
      'synthetic_false_friend',
      'Eggless Chocolate Cake',
      'no egg sponge cake',
      'Sweets & Desserts',
      'Recipe Estimate',
    ),
    (
      'synthetic_false_friend',
      'Eggless Vanilla Sponge Cake',
      'egg-free bakery cake',
      'Sweets & Desserts',
      'Recipe Estimate',
    ),
    (
      'synthetic_false_friend',
      'Dairy-Free Oat Yogurt',
      'non-dairy vegan yogurt',
      'Dairy & Beverages',
      'ICMR_NIN_USDA',
    ),
    (
      'synthetic_false_friend',
      'Non-Dairy Coconut Creamer',
      'dairy free coffee creamer',
      'Dairy & Beverages',
      'ICMR_NIN_USDA',
    ),
    (
      'synthetic_false_friend',
      'Butternut Squash (Raw)',
      'winter squash pumpkin',
      'Fruits & Produce',
      'ICMR_NIN_USDA',
    ),
    (
      'synthetic_false_friend',
      'Peanut Butter (Unsweetened)',
      'groundnut spread',
      'Nuts & Seeds',
      'ICMR_NIN_USDA',
    ),
    (
      'synthetic_false_friend',
      'Coconut Milk (Unsweetened)',
      'nariyal doodh',
      'Dairy & Beverages',
      'ICMR_NIN_USDA',
    ),
    (
      'synthetic_false_friend',
      'Soya Chaap Curry',
      'mock meat soy curry',
      'Vegetarian Curries',
      'Recipe Estimate',
    ),
    (
      'synthetic_false_friend',
      'Eggplant Curry (Brinjal)',
      'aubergine baingan',
      'Vegetarian Curries',
      'Recipe Estimate',
    ),
    (
      'synthetic_false_friend',
      'Gluten-Free Buckwheat Roti',
      'no gluten kuttu flatbread',
      'Breads & Flatbreads',
      'ICMR-NIN IFCT 2017',
    ),
  ];

  for (final (bucket, name, aliases, cat, src) in syntheticEdges) {
    final res = FoodCatalogTagger.classify(
      name: name,
      aliases: aliases,
      category: cat,
      source: src,
    );
    rows.add(
      _CsvCandidate(
        foodId: 0,
        name: name,
        aliases: aliases,
        category: cat,
        source: src,
        dietTags: res.dietTags,
        allergenTags: res.allergenTags,
        tagsVerified: res.tagsVerified,
        isSingleIngredient: res.isSingleIngredient,
        bucket: bucket,
      ),
    );
  }

  // 6. Ambiguous QSR / Street / Sweets / Curries (top up to 200)
  addFromQuery(
    'ambiguous_qsr_street_sweets',
    "SELECT * FROM foods WHERE tags_verified = 0 AND category IN ('QSR & Dining', 'Street Food', 'Sweets & Desserts', 'Vegetarian Curries', 'Global Bowls') ORDER BY id LIMIT 36;",
  );

  if (rows.length < 200) {
    final needed = 200 - rows.length;
    addFromQuery(
      'ambiguous_sample_extra',
      'SELECT * FROM foods WHERE tags_verified = 0 ORDER BY id DESC LIMIT ?;',
      [needed],
    );
  }

  final buf = StringBuffer()
    ..writeln(
      'food_id,name,aliases,category,source,expected_diet_tags,'
      'expected_allergen_tags,expected_tags_verified,'
      'expected_is_single_ingredient,bucket',
    );
  for (final r in rows.take(200)) {
    buf.writeln([
      r.foodId.toString(),
      _csvCell(r.name),
      _csvCell(r.aliases),
      _csvCell(r.category),
      _csvCell(r.source),
      _csvCell(r.dietTags ?? 'NULL'),
      _csvCell(r.allergenTags ?? 'NULL'),
      r.tagsVerified.toString(),
      r.isSingleIngredient.toString(),
      _csvCell(r.bucket),
    ].join(','));
  }

  outFile.writeAsStringSync(buf.toString());
  stdout.writeln(
    'Generated ${outFile.path} (${rows.take(200).length} rows) - '
    'FLAGGED FOR OWNER MANUAL REVIEW.',
  );
}

String _csvCell(String value) {
  if (value.contains(',') || value.contains('"') || value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

class _ReferenceFoodSeed {
  const _ReferenceFoodSeed({
    required this.id,
    required this.uuid,
    required this.name,
    required this.category,
    required this.region,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.iconSvg,
    required this.source,
    required this.aliases,
    required this.portions,
    required this.nutrientsPer100g,
  });

  final int id;
  final String uuid;
  final String name;
  final String category;
  final String region;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final String iconSvg;
  final String source;
  final String aliases;
  final List<(String, double, int)> portions;
  final Map<int, double> nutrientsPer100g;
}

class _CsvCandidate {
  const _CsvCandidate({
    required this.foodId,
    required this.name,
    required this.aliases,
    required this.category,
    required this.source,
    required this.dietTags,
    required this.allergenTags,
    required this.tagsVerified,
    required this.isSingleIngredient,
    required this.bucket,
  });

  final int foodId;
  final String name;
  final String aliases;
  final String category;
  final String source;
  final String? dietTags;
  final String? allergenTags;
  final int tagsVerified;
  final int isSingleIngredient;
  final String bucket;
}
