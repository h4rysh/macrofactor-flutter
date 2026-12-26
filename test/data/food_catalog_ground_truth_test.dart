import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/nutrition/food_catalog_tagger.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  group('FoodCatalogTagger.isCompatible', () {
    test('enforces exact canonical dietType -> allowed tags rules', () {
      // vegan: requires |vegan| & tagsVerified == 1
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|vegan|vegetarian|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'vegan',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|vegetarian|dairy|',
          allergenTags: '|dairy|',
          tagsVerified: 1,
          dietType: 'vegan',
          userAllergies: const {},
        ),
        isFalse,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|egg|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'vegan',
          userAllergies: const {},
        ),
        isFalse,
      );

      // pure_veg: requires |vegetarian| (dairy ok, no egg/fish/meat)
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|vegetarian|dairy|',
          allergenTags: '|dairy|',
          tagsVerified: 1,
          dietType: 'pure_veg',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|vegan|vegetarian|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'pure_veg',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|egg|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'pure_veg',
          userAllergies: const {},
        ),
        isFalse,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|fish|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'pure_veg',
          userAllergies: const {},
        ),
        isFalse,
      );

      // eggetarian: requires |vegetarian| or |egg| (dairy & egg ok, no fish/meat)
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|egg|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'eggetarian',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|egg|dairy|',
          allergenTags: '|dairy|',
          tagsVerified: 1,
          dietType: 'eggetarian',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|vegetarian|dairy|',
          allergenTags: '|dairy|',
          tagsVerified: 1,
          dietType: 'eggetarian',
          userAllergies: const {},
        ),
        isTrue,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|fish|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'eggetarian',
          userAllergies: const {},
        ),
        isFalse,
      );
      expect(
        FoodCatalogTagger.isCompatible(
          dietTags: '|meat|',
          allergenTags: '',
          tagsVerified: 1,
          dietType: 'eggetarian',
          userAllergies: const {},
        ),
        isFalse,
      );

      // non_veg & standard: allow all diets when no allergies match
      for (final diet in ['non_veg', 'standard']) {
        for (final tags in [
          '|vegan|vegetarian|',
          '|vegetarian|dairy|',
          '|egg|',
          '|fish|',
          '|meat|',
        ]) {
          expect(
            FoodCatalogTagger.isCompatible(
              dietTags: tags,
              allergenTags: '',
              tagsVerified: 1,
              dietType: diet,
              userAllergies: const {},
            ),
            isTrue,
          );
        }
      }
    });

    test(
      'treats unknown/unverified as incompatible on strict diets or allergies',
      () {
        for (final strictDiet in ['vegan', 'pure_veg', 'eggetarian']) {
          expect(
            FoodCatalogTagger.isCompatible(
              dietTags: null,
              allergenTags: null,
              tagsVerified: 0,
              dietType: strictDiet,
              userAllergies: const {},
            ),
            isFalse,
            reason: '$strictDiet must reject unverified foods',
          );
        }

        // non_veg / standard with no allergies allows unverified
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: null,
            allergenTags: null,
            tagsVerified: 0,
            dietType: 'non_veg',
            userAllergies: const {},
          ),
          isTrue,
        );

        // non_veg / standard with allergies MUST reject unverified
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: null,
            allergenTags: null,
            tagsVerified: 0,
            dietType: 'non_veg',
            userAllergies: {'nuts'},
          ),
          isFalse,
        );
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: '|meat|',
            allergenTags: null,
            tagsVerified: 1,
            dietType: 'standard',
            userAllergies: {'dairy'},
          ),
          isFalse,
        );

        // Allergen intersection check
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: '|vegan|vegetarian|',
            allergenTags: '|nuts|',
            tagsVerified: 1,
            dietType: 'vegan',
            userAllergies: {'nuts'},
          ),
          isFalse,
        );
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: '|vegan|vegetarian|',
            allergenTags: '|soy|',
            tagsVerified: 1,
            dietType: 'vegan',
            userAllergies: {'nuts'},
          ),
          isTrue,
        );
      },
    );
  });

  group('FoodCatalogTagger.classify false friends & composites', () {
    test('handles false friends without substring false positives', () {
      final eggplant = FoodCatalogTagger.classify(
        name: 'Eggplant (Raw)',
        aliases: 'brinjal baingan',
        category: 'Fruits & Produce',
        source: 'ICMR_NIN_USDA',
      );
      expect(eggplant.tagsVerified, 1);
      expect(eggplant.dietTags, '|vegan|vegetarian|');
      expect(eggplant.allergenTags, '');
      expect(eggplant.isSingleIngredient, 1);

      final eggless = FoodCatalogTagger.classify(
        name: 'Eggless Chocolate Cake',
        aliases: 'no egg sponge cake',
        category: 'Sweets & Desserts',
        source: 'Recipe Estimate',
      );
      expect(eggless.dietTags?.contains('|egg|') ?? false, isFalse);
      expect(eggless.isSingleIngredient, 0);

      final dairyFree = FoodCatalogTagger.classify(
        name: 'Dairy-Free Oat Yogurt',
        aliases: 'non-dairy vegan yogurt',
        category: 'Dairy & Beverages',
        source: 'ICMR_NIN_USDA',
      );
      expect(dairyFree.dietTags?.contains('|dairy|') ?? false, isFalse);
      expect(dairyFree.allergenTags?.contains('|dairy|') ?? false, isFalse);

      final almondMilk = FoodCatalogTagger.classify(
        name: 'Almond Milk (Unsweetened) (Standard 100g)',
        aliases: 'almond milk vegan',
        category: 'Dairy & Beverages',
        source: 'ICMR_NIN_USDA',
      );
      expect(almondMilk.tagsVerified, 1);
      expect(almondMilk.dietTags, '|vegan|vegetarian|');
      expect(almondMilk.allergenTags, '|nuts|');
      expect(almondMilk.isSingleIngredient, 1);

      final coconutMilk = FoodCatalogTagger.classify(
        name: 'Coconut Milk (Fresh)',
        aliases: 'nariyal doodh',
        category: 'Dairy & Beverages',
        source: 'ICMR-NIN IFCT 2017',
      );
      expect(coconutMilk.tagsVerified, 1);
      expect(coconutMilk.dietTags, '|vegan|vegetarian|');
      expect(coconutMilk.allergenTags, '');

      final butternut = FoodCatalogTagger.classify(
        name: 'Butternut Squash (Raw)',
        aliases: 'squash pumpkin',
        category: 'Fruits & Produce',
        source: 'ICMR_NIN_USDA',
      );
      expect(butternut.tagsVerified, 1);
      expect(butternut.dietTags, '|vegan|vegetarian|');
      expect(butternut.allergenTags, '');

      final peanutButter = FoodCatalogTagger.classify(
        name: 'Peanut Butter (Unsweetened)',
        aliases: 'groundnut spread',
        category: 'Nuts & Seeds',
        source: 'ICMR_NIN_USDA',
      );
      expect(peanutButter.tagsVerified, 1);
      expect(peanutButter.dietTags, '|vegan|vegetarian|');
      expect(peanutButter.allergenTags, '|nuts|');

      final soyaChaap = FoodCatalogTagger.classify(
        name: 'Soya Chaap (Plain)',
        aliases: 'mock meat soy',
        category: 'Vegetarian Curries',
        source: 'Recipe Estimate',
      );
      expect(soyaChaap.dietTags?.contains('|meat|') ?? false, isFalse);
      expect(soyaChaap.isSingleIngredient, 0);
    });

    test(
      'flags composite dishes as isSingleIngredient = 0 and ambiguous NULL',
      () {
        final composites = [
          ('Poha (Kanda Poha)', 'Rice & Grains', 'Recipe Estimate'),
          ('Vegetable Kurma', 'Vegetarian Curries', 'Recipe Estimate'),
          ('Chicken Biryani (Hyderabadi)', 'Rice & Grains', 'Recipe Estimate'),
          ('Plain Naan (Tandoori)', 'Breads & Flatbreads', 'Recipe Estimate'),
          ('Kalakand (Milk Cake)', 'Sweets & Desserts', 'Recipe Estimate'),
          ('Dal Tadka (Yellow Toor Dal)', 'Dals & Lentils', 'Recipe Estimate'),
        ];

        for (final (name, category, source) in composites) {
          final res = FoodCatalogTagger.classify(
            name: name,
            category: category,
            source: source,
          );
          expect(res.isSingleIngredient, 0, reason: '$name is composite');
          expect(res.tagsVerified, 0, reason: '$name is ambiguous');
          expect(res.dietTags, isNull, reason: '$name dietTags must be NULL');
          expect(
            res.allergenTags,
            isNull,
            reason: '$name allergenTags must be NULL',
          );
        }

        final dalMakhani = FoodCatalogTagger.classify(
          name: 'Dal Makhani (Black Urad Dal + Butter)',
          category: 'Dals & Lentils',
          source: 'Recipe Estimate',
        );
        expect(dalMakhani.isSingleIngredient, 0);
        expect(
          FoodCatalogTagger.isCompatible(
            dietTags: dalMakhani.dietTags,
            allergenTags: dalMakhani.allergenTags,
            tagsVerified: dalMakhani.tagsVerified,
            dietType: 'vegan',
            userAllergies: const {},
          ),
          isFalse,
        );
      },
    );
  });

  group('foods_master.db audit & ground-truth CSV', () {
    test('foods_master.db has schema columns, verified invariants & ref foods', () {
      final dbFile = File('assets/database/foods_master.db');
      expect(dbFile.existsSync(), isTrue);

      final db = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
      try {
        final cols = db
            .select("PRAGMA table_info('foods');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          cols,
          containsAll([
            'diet_tags',
            'allergen_tags',
            'tags_verified',
            'is_single_ingredient',
          ]),
        );

        // Invariant: unverified => NULL tags; verified => non-null tags
        final badUnverified =
            db.select('''
          SELECT COUNT(*) AS cnt FROM foods
          WHERE tags_verified = 0
            AND (diet_tags IS NOT NULL OR allergen_tags IS NOT NULL);
        ''').first['cnt']
                as int;
        expect(badUnverified, 0);

        final badVerified =
            db.select('''
          SELECT COUNT(*) AS cnt FROM foods
          WHERE tags_verified = 1
            AND (diet_tags IS NULL OR allergen_tags IS NULL);
        ''').first['cnt']
                as int;
        expect(badVerified, 0);

        // Boiled Egg Whole in Dairy & Eggs
        final eggRows = db.select('''
          SELECT id, category, diet_tags, allergen_tags, tags_verified, is_single_ingredient
          FROM foods WHERE id = 98;
        ''');
        expect(eggRows, isNotEmpty);
        expect(eggRows.first['category'], 'Dairy & Eggs');
        expect(eggRows.first['diet_tags'], '|egg|');
        expect(eggRows.first['allergen_tags'], '');
        expect(eggRows.first['tags_verified'], 1);
        expect(eggRows.first['is_single_ingredient'], 1);

        // Tofu single-ingredient
        final tofuRows = db.select('''
          SELECT id, diet_tags, allergen_tags, tags_verified, is_single_ingredient
          FROM foods WHERE id = 5839;
        ''');
        expect(tofuRows, isNotEmpty);
        expect(tofuRows.first['diet_tags'], '|vegan|vegetarian|');
        expect(tofuRows.first['allergen_tags'], '|soy|');
        expect(tofuRows.first['tags_verified'], 1);
        expect(tofuRows.first['is_single_ingredient'], 1);

        // Spinach raw plain
        final spinachRows = db.select('''
          SELECT id, diet_tags, allergen_tags, tags_verified, is_single_ingredient
          FROM foods WHERE id = 5251;
        ''');
        expect(spinachRows, isNotEmpty);
        expect(spinachRows.first['diet_tags'], '|vegan|vegetarian|');
        expect(spinachRows.first['allergen_tags'], '');
        expect(spinachRows.first['tags_verified'], 1);
        expect(spinachRows.first['is_single_ingredient'], 1);

        // Seeded missing ICMR reference foods with nutrients & portion units
        for (final expectedPattern in [
          '%Ragi%',
          '%Oil Sardine%',
          '%Indian Mackerel%',
          '%Cane Jaggery%',
        ]) {
          final rows = db.select(
            '''
            SELECT id, name, category, source, diet_tags, allergen_tags, tags_verified, is_single_ingredient
            FROM foods
            WHERE name LIKE ? AND is_single_ingredient = 1 AND tags_verified = 1;
          ''',
            [expectedPattern],
          );
          expect(
            rows,
            isNotEmpty,
            reason: 'Expected seeded single-ingredient food $expectedPattern',
          );
          final foodId = rows.first['id'] as int;
          final nutrientCount =
              db.select(
                    'SELECT COUNT(*) AS cnt FROM food_nutrients WHERE food_id = ?;',
                    [foodId],
                  ).first['cnt']
                  as int;
          expect(
            nutrientCount,
            greaterThanOrEqualTo(5),
            reason: '$expectedPattern must have micronutrient rows',
          );
          final portionCount =
              db.select(
                    'SELECT COUNT(*) AS cnt FROM portion_units WHERE food_id = ?;',
                    [foodId],
                  ).first['cnt']
                  as int;
          expect(
            portionCount,
            greaterThanOrEqualTo(2),
            reason: '$expectedPattern must have portion_units rows',
          );
        }
      } finally {
        db.close();
      }
    });

    test('~200-row ground-truth CSV matches FoodCatalogTagger & DB', () {
      final csvFile = File('test/fixtures/food_catalog_ground_truth.csv');
      expect(csvFile.existsSync(), isTrue);

      final lines = csvFile
          .readAsLinesSync()
          .where((l) => l.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThanOrEqualTo(181)); // header + >= 180 rows

      final header = _parseCsvLine(lines.first);
      expect(
        header,
        equals([
          'food_id',
          'name',
          'aliases',
          'category',
          'source',
          'expected_diet_tags',
          'expected_allergen_tags',
          'expected_tags_verified',
          'expected_is_single_ingredient',
          'bucket',
        ]),
      );

      final allText = lines.skip(1).join('\n').toLowerCase();
      for (final requiredTerm in [
        'poha',
        'kurma',
        'biryani',
        'naan',
        'cake',
        'ghee',
        'eggplant',
        'eggless',
        'dairy-free',
        'ragi',
        'sardine',
        'mackerel',
        'jaggery',
        'tofu',
        'boiled egg',
        'spinach',
      ]) {
        expect(
          allText.contains(requiredTerm),
          isTrue,
          reason: 'Ground-truth CSV must cover "$requiredTerm"',
        );
      }

      final db = sqlite3.open(
        'assets/database/foods_master.db',
        mode: OpenMode.readOnly,
      );
      try {
        for (var i = 1; i < lines.length; i++) {
          final cols = _parseCsvLine(lines[i]);
          expect(cols.length, 10, reason: 'Malformed CSV line ${i + 1}');

          final foodId = int.parse(cols[0]);
          final name = cols[1];
          final aliases = cols[2];
          final category = cols[3];
          final source = cols[4];
          final expectedDiet = cols[5] == 'NULL' ? null : cols[5];
          final expectedAllergen = cols[6] == 'NULL' ? null : cols[6];
          final expectedVerified = int.parse(cols[7]);
          final expectedSingle = int.parse(cols[8]);

          final res = FoodCatalogTagger.classify(
            name: name,
            aliases: aliases,
            category: category,
            source: source,
          );
          expect(
            res.dietTags,
            expectedDiet,
            reason: 'dietTags mismatch on row $i ($name)',
          );
          expect(
            res.allergenTags,
            expectedAllergen,
            reason: 'allergenTags mismatch on row $i ($name)',
          );
          expect(
            res.tagsVerified,
            expectedVerified,
            reason: 'tagsVerified mismatch on row $i ($name)',
          );
          expect(
            res.isSingleIngredient,
            expectedSingle,
            reason: 'isSingleIngredient mismatch on row $i ($name)',
          );

          if (foodId > 0) {
            final dbRows = db.select(
              'SELECT diet_tags, allergen_tags, tags_verified, is_single_ingredient FROM foods WHERE id = ?;',
              [foodId],
            );
            expect(dbRows, isNotEmpty, reason: 'Missing DB food $foodId');
            expect(dbRows.first['diet_tags'], expectedDiet);
            expect(dbRows.first['allergen_tags'], expectedAllergen);
            expect(dbRows.first['tags_verified'], expectedVerified);
            expect(dbRows.first['is_single_ingredient'], expectedSingle);
          }
        }
      } finally {
        db.close();
      }
    });
  });
}

List<String> _parseCsvLine(String line) {
  final result = <String>[];
  final buffer = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        buffer.write('"');
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (ch == ',' && !inQuotes) {
      result.add(buffer.toString());
      buffer.clear();
    } else {
      buffer.write(ch);
    }
  }
  result.add(buffer.toString());
  return result;
}
