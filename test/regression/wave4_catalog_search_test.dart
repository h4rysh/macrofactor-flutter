import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/nutrition/food_search_ranker.dart';
import 'package:sique/presentation/widgets/food/search_food_result_tile.dart';
import 'package:sique/presentation/widgets/food_search_indian_staples.dart';
import 'package:sique/presentation/widgets/food_svg_icon.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';

void main() {
  const masterDbPath = 'assets/database/foods_master.db';

  group('Wave 4: Catalog v2 Sync, Search Ranking, Aliases & SVG Pruning', () {
    test(
      'bundled_catalog_version upgrades stale DB to v2 and preserves custom foods',
      () {
        final masterFile = File(masterDbPath);
        expect(masterFile.existsSync(), isTrue);

        // Open a temporary copy of an old-style DB (simulate pre-v2 install).
        final tempDir = Directory.systemTemp.createTempSync('sique_wave4_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final oldDbPath = '${tempDir.path}/old_sique.db';
        masterFile.copySync(oldDbPath);

        final rawDb = sqlite3.open(oldDbPath);
        final appDb = AppDatabase(rawDb, dbPath: oldDbPath);
        addTearDown(appDb.close);

        // Simulate pre-v2 state: delete v2 seeded rows, reset a known clone row's
        // is_verified to 1 and region to legacy 'North', remove version key,
        // and add a user custom food (id < 0).
        rawDb.execute('DELETE FROM foods WHERE id >= 9001;');
        rawDb.execute('DELETE FROM portion_units WHERE food_id >= 9001;');
        rawDb.execute(
          "UPDATE foods SET is_verified = 1, region = 'North', icon_svg = 'i2.svg' WHERE id = 408;",
        );
        rawDb.execute(
          "DELETE FROM app_settings WHERE key = '${AppDatabase.bundledCatalogVersionKey}';",
        );
        appDb.insertFood(
          const FoodItem(
            id: -101,
            uuid: 'user-custom-shake-101',
            name: 'My Custom Post-Workout Shake',
            category: 'Sports Nutrition',
            region: 'Global',
            caloriesPer100g: 180.0,
            proteinPer100g: 22.0,
            carbsPer100g: 16.0,
            fatPer100g: 3.0,
            fiberPer100g: 2.0,
            iconSvg: 'i301.svg',
            source: 'User Custom',
            aliases: 'custom shake',
            isVerified: false,
          ),
        );

        // Execute v2 catalog sync against master DB.
        final synced = AppDatabase.syncBundledMasterCatalogFromFile(
          rawDb,
          masterDbPath,
        );
        expect(synced, isTrue);

        // Version persisted in app_settings inside transaction.
        final versionRow = rawDb.select(
          "SELECT value FROM app_settings WHERE key = '${AppDatabase.bundledCatalogVersionKey}' LIMIT 1;",
        );
        expect(versionRow, isNotEmpty);
        expect(
          versionRow.first['value'],
          AppDatabase.currentCatalogVersion.toString(),
        );

        // Newly seeded v2 food merged with portion units.
        final shawarma = appDb.getFoodById(9001);
        expect(shawarma, isNotNull);
        expect(shawarma!.name, 'Chicken Shawarma Roll');
        expect(shawarma.portionUnits, isNotEmpty);

        // Back-propagated visibility, normalized region, and SVG on bundled clone row.
        final cloneRow = rawDb
            .select(
              'SELECT is_verified, region, icon_svg FROM foods WHERE id = 408;',
            )
            .first;
        expect(cloneRow['is_verified'], -1);
        expect(cloneRow['region'], 'North Indian');
        expect(cloneRow['icon_svg'], 'i201.svg');

        // User custom food preserved untouched.
        final custom = appDb.getFoodById(-101);
        expect(custom, isNotNull);
        expect(custom!.name, 'My Custom Post-Workout Shake');

        // Subsequent sync is a no-op because bundled_catalog_version == 2.
        final syncedAgain = AppDatabase.syncBundledMasterCatalogFromFile(
          rawDb,
          masterDbPath,
        );
        expect(syncedAgain, isFalse);
      },
    );

    test(
      'Top-5 search rankings return canonical staples with zero synthetic clones',
      () {
        final tempDir = Directory.systemTemp.createTempSync('sique_search_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final dbPath = '${tempDir.path}/master_copy.db';
        File(masterDbPath).copySync(dbPath);

        final rawDb = sqlite3.open(dbPath);
        final appDb = AppDatabase(rawDb, dbPath: dbPath);
        addTearDown(appDb.close);

        final syntheticPattern = RegExp(
          r'Fresh ·|Regular Serving|Extra Protein|Low Oil / Air-Fried|'
          r'Large / Double| - Standard$|Light / Diet Prep|Mini / Small|'
          r'Small / Half|\((North|South|East|West) Style\)$',
        );

        final expectedQueries = <String, String>{
          'shawarma': 'shawarma',
          'chicken fried rice': 'chicken fried rice',
          'hakka noodles': 'hakka noodles',
          'kothu parotta': 'kothu parotta',
          'momos': 'momos',
          'peanut butter': 'peanut butter',
          'chicken': 'chicken',
          'dosa': 'dosa',
          'biryani': 'biryani',
        };

        for (final entry in expectedQueries.entries) {
          final rawResults = appDb.foodDao.searchFoodsFiltered(
            entry.key,
            limit: 30,
          );
          final ranked = FoodSearchRanker.rank(rawResults, entry.key);
          expect(
            ranked,
            isNotEmpty,
            reason: 'Expected results for query "${entry.key}"',
          );

          final top5 = ranked.take(5).toList();
          expect(
            top5.any((f) => f.name.toLowerCase().contains(entry.value)),
            isTrue,
            reason:
                'Expected "${entry.value}" in top 5 for "${entry.key}", got ${top5.map((f) => f.name).toList()}',
          );

          for (final item in ranked) {
            expect(
              syntheticPattern.hasMatch(item.name),
              isFalse,
              reason:
                  'Synthetic clone "${item.name}" leaked into results for "${entry.key}"',
            );
          }
        }

        // Empty-query browse ranks popular Indian staples first (no synthetic clones).
        final emptyBrowse = appDb.foodDao.searchFoodsFiltered('', limit: 25);
        expect(emptyBrowse, isNotEmpty);
        expect(
          emptyBrowse.any((f) => f.name.toLowerCase().contains('masala chai')),
          isTrue,
        );

        // Street Food and Indo-Chinese filter pills return clean matching results.
        final streetResults = appDb.foodDao.searchFoodsFiltered(
          '',
          filterKey: 'streetFood',
          limit: 20,
        );
        expect(streetResults, isNotEmpty);

        final indoChineseResults = appDb.foodDao.searchFoodsFiltered(
          '',
          filterKey: 'indoChinese',
          limit: 20,
        );
        expect(indoChineseResults, isNotEmpty);
      },
    );

    test(
      'Historical food_logs referencing soft-hidden synthetic food_id still resolve via getFoodById',
      () {
        final tempDir = Directory.systemTemp.createTempSync('sique_hist_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final dbPath = '${tempDir.path}/master_copy.db';
        File(masterDbPath).copySync(dbPath);

        final rawDb = sqlite3.open(dbPath);
        final appDb = AppDatabase(rawDb, dbPath: dbPath);
        addTearDown(appDb.close);

        // Pick a soft-hidden synthetic clone row (is_verified = -1).
        final hiddenRow = rawDb
            .select(
              'SELECT id, name FROM foods WHERE is_verified = -1 LIMIT 1;',
            )
            .first;
        final hiddenId = hiddenRow['id'] as int;
        final hiddenName = hiddenRow['name'] as String;

        // Excluded from search...
        final searchHits = appDb.foodDao.searchFoods(hiddenName, limit: 50);
        expect(searchHits.any((f) => f.id == hiddenId), isFalse);

        // ...but still resolvable by getFoodById and historical food_logs!
        final resolved = appDb.getFoodById(hiddenId);
        expect(resolved, isNotNull);
        expect(resolved!.id, hiddenId);
        expect(resolved.name, hiddenName);

        final logId = appDb.insertFoodLog(
          FoodLogEntry(
            date: '2026-12-12',
            mealType: MealType.lunch,
            foodId: hiddenId,
            foodName: hiddenName,
            servingQuantity: 1.0,
            unitName: '100g',
            gramWeight: 100.0,
            calories: resolved.caloriesPer100g,
            protein: resolved.proteinPer100g,
            carbs: resolved.carbsPer100g,
            fat: resolved.fatPer100g,
            fiber: resolved.fiberPer100g,
            oilModifier: OilModifier.none,
            loggedAt: DateTime(2026, 12, 12, 13, 0),
            iconSvg: resolved.iconSvg,
          ),
        );
        expect(logId, greaterThan(0));
        final logs = appDb.getFoodLogsForDate('2026-12-12');
        expect(logs, hasLength(1));
        expect(appDb.getFoodById(logs.first.foodId)?.name, hiddenName);
      },
    );

    test(
      'IndianFoodAliases.resolveAlias translates per-token vernacular terms',
      () {
        expect(IndianFoodAliases.resolveAlias('boiled anda'), 'boiled egg');
        expect(
          IndianFoodAliases.resolveAlias('kozhi biryani'),
          'chicken biryani',
        );
        expect(
          IndianFoodAliases.resolveAlias('chicken chawal'),
          'chicken rice',
        );
        expect(IndianFoodAliases.resolveAlias('kottu parota'), 'kothu parotta');
        expect(IndianFoodAliases.resolveAlias('shavarma'), 'shawarma');
        expect(IndianFoodAliases.resolveAlias('dahi'), 'curd');
        expect(IndianFoodAliases.resolveAlias('chai'), 'tea');
        expect(IndianFoodAliases.resolveAlias('chicken'), isNull);
      },
    );

    test(
      'Every icon_svg in foods_master.db resolves to an existing file and assets/foods <= 50 SVGs',
      () {
        final foodsDir = Directory('assets/foods');
        expect(foodsDir.existsSync(), isTrue);

        final svgFiles = foodsDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.svg'))
            .toList();
        expect(
          svgFiles.length,
          lessThanOrEqualTo(50),
          reason: 'Expected pruned SVG set <= 50, found ${svgFiles.length}',
        );

        final db = sqlite3.open(masterDbPath, mode: OpenMode.readOnly);
        addTearDown(db.close);

        final distinctIcons = db
            .select('SELECT DISTINCT icon_svg FROM foods;')
            .map((r) => r['icon_svg'] as String)
            .toList();
        expect(distinctIcons, isNotEmpty);

        for (final icon in distinctIcons) {
          final resolved = FoodSvgIcon(iconName: icon).resolvedIconSvg;
          final assetFile = File('assets/foods/$resolved');
          expect(
            assetFile.existsSync(),
            isTrue,
            reason:
                'icon_svg "$icon" normalized to "$resolved" does not exist on disk',
          );
        }
      },
    );

    testWidgets(
      'SearchFoodResultTile renders tabular macro line without SiqueBadge clutter and handles staged tap',
      (tester) async {
        var quickStageCount = 0;
        var stagedTapCount = 0;

        const food = FoodItem(
          id: 9001,
          uuid: 'sique-v2-chicken-shawarma-roll',
          name: 'Chicken Shawarma Roll',
          category: 'Middle Eastern & Grill',
          region: 'Middle Eastern',
          caloriesPer100g: 215.0,
          proteinPer100g: 14.5,
          carbsPer100g: 22.0,
          fatPer100g: 7.8,
          fiberPer100g: 1.8,
          iconSvg: 'i201.svg',
          source: 'COOKED_GLOBAL',
          aliases: 'shawarma',
          isVerified: true,
          portionUnits: [
            PortionUnit(
              id: 1,
              foodId: 9001,
              unitName: '100g',
              gramWeight: 100.0,
              isDefault: true,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SearchFoodResultTile(
                food: food,
                searchQuery: 'shawarma',
                index: 0,
                totalCount: 1,
                isStaged: true,
                stagedCount: 2,
                onTap: () {},
                onQuickStage: () => quickStageCount++,
                onStagedTap: () => stagedTapCount++,
              ),
            ),
          ),
        );

        // No 5-badge SiqueBadge clutter.
        expect(find.byType(SiqueBadge), findsNothing);
        // Clean tabular macro line present.
        expect(
          find.textContaining('215 kcal · 15P · 22C · 8F'),
          findsOneWidget,
        );
        // Staged quantity badge '2×' shown and opens staging sheet on tap.
        expect(find.text('2×'), findsOneWidget);
        await tester.tap(find.text('2×'));
        await tester.pumpAndSettle();

        expect(stagedTapCount, 1);
        expect(quickStageCount, 0);
      },
    );
  });
}
