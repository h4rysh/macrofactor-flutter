import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firestore_user_hydrator.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/food_models.dart';

void main() {
  group('Wave 1 audit regression fixes', () {
    test(
      'schema migrates to v10 with sync_uuid, updated_at, and deleted_at',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        expect(DatabaseMigrations.currentVersion, 10);
        final version =
            db.rawDb.select('PRAGMA user_version;').first.values.first as int;
        expect(version, 10);

        final foodLogCols = db.rawDb
            .select("PRAGMA table_info('food_logs');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          foodLogCols,
          containsAll(['sync_uuid', 'updated_at', 'deleted_at']),
        );

        final waterLogCols = db.rawDb
            .select("PRAGMA table_info('water_logs');")
            .map((r) => r['name'] as String)
            .toSet();
        expect(
          waterLogCols,
          containsAll(['sync_uuid', 'updated_at', 'deleted_at']),
        );
      },
    );

    test(
      'soft-deleted food log tombstone prevents resurrection on hydration',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final entry = FoodLogEntry(
          date: '2026-12-25',
          mealType: MealType.lunch,
          foodId: 1,
          foodName: 'Paneer Bhurji',
          servingQuantity: 1,
          unitName: 'bowl',
          gramWeight: 150,
          calories: 320,
          protein: 22,
          carbs: 8,
          fat: 22,
          fiber: 2,
          oilModifier: OilModifier.none,
          loggedAt: DateTime(2026, 12, 25, 13, 0),
          syncUuid: 'sync-uuid-offline-delete-1',
        );
        final id = db.foodDao.insertFoodLog(entry, userId: 'alice');
        expect(
          db.foodDao.getFoodLogsForDate('2026-12-25', userId: 'alice').length,
          1,
        );

        db.foodDao.deleteFoodLog(id, userId: 'alice');
        expect(
          db.foodDao.getFoodLogsForDate('2026-12-25', userId: 'alice'),
          isEmpty,
        );

        FirestoreUserHydrator.applyCloudSnapshotToDatabase(
          db,
          CloudUserSnapshot(
            dailyLogs: [
              {
                'date': '2026-12-25',
                'foodLogs': [BackupCodec.foodLogToMap(entry)],
              },
            ],
          ),
          userId: 'alice',
        );

        expect(
          db.foodDao.getFoodLogsForDate('2026-12-25', userId: 'alice'),
          isEmpty,
        );
      },
    );

    test(
      'hydration preserves custom food tags and remaps recipe/repeat IDs',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        // Seed Bob's custom food at id = -1 to force a collision for Alice.
        db.foodDao.insertFood(
          const FoodItem(
            id: -1,
            uuid: 'custom_bob_1',
            name: 'Bob Shake',
            category: 'Custom',
            region: 'Global',
            caloriesPer100g: 100,
            proteinPer100g: 20,
            carbsPer100g: 5,
            fatPer100g: 1,
            fiberPer100g: 0,
            iconSvg: 'i1.svg',
            source: 'Custom',
            aliases: '',
            isVerified: false,
          ),
          userId: 'bob',
        );

        FirestoreUserHydrator.applyCloudSnapshotToDatabase(
          db,
          const CloudUserSnapshot(
            customFoods: [
              {
                'id': -1,
                'uuid': 'custom_alice_1',
                'name': 'Alice Oats',
                'category': 'Custom',
                'region': 'India',
                'caloriesPer100g': 380,
                'proteinPer100g': 14,
                'carbsPer100g': 65,
                'fatPer100g': 7,
                'fiberPer100g': 10,
                'iconSvg': 'i1.svg',
                'source': 'Custom',
                'aliases': '',
                'diet_tags': 'vegan,vegetarian',
                'allergen_tags': 'gluten',
                'tags_verified': 1,
                'is_single_ingredient': 1,
              },
            ],
            repeatItems: [
              {
                'id': 'rep_1',
                'food_id': -1,
                'food_name': 'Alice Oats',
                'meal_type': 'breakfast',
                'hour': 8,
                'serving_quantity': 1,
                'unit_name': 'bowl',
                'gram_weight': 60,
                'calories': 228,
                'protein': 8.4,
                'carbs': 39,
                'fat': 4.2,
                'fiber': 6,
                'created_at': '2026-12-25T08:00:00Z',
              },
            ],
          ),
          userId: 'alice',
        );

        final aliceFoods = db.foodDao.getCustomFoods(userId: 'alice');
        expect(aliceFoods.length, 1);
        final aliceFood = aliceFoods.first;
        expect(aliceFood.id, isNot(-1));
        expect(aliceFood.id, lessThan(0));
        expect(aliceFood.dietTags, 'vegan,vegetarian');
        expect(aliceFood.allergenTags, 'gluten');
        expect(aliceFood.tagsVerified, 0);
        expect(aliceFood.isSingleIngredient, 1);

        final repeats = db.diaryToolsDao.getAllRepeatItems(userId: 'alice');
        expect(repeats.length, 1);
        expect(repeats.first.foodId, aliceFood.id);
      },
    );
  });
}
