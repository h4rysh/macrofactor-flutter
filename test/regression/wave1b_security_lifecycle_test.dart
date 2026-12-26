import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/open_food_facts_service.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/screens/data_export_screen.dart';
import 'package:sqlite3/sqlite3.dart';

class _StubHttpClient extends http.BaseClient {
  _StubHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;

  http.BaseRequest? lastRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    lastRequest = request;
    return _handler(request);
  }
}

void main() {
  group('Wave 1b Security & Lifecycle Hardening', () {
    test('backup restore remaps customFoods with id >= 0 to negative IDs', () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      // Seed a bundled catalog row (id > 0) with verified allergen tags.
      const bundled = FoodItem(
        id: 42,
        uuid: 'ifct_peanut_chikki',
        name: 'Peanut Chikki',
        category: 'Snacks',
        region: 'Indian',
        caloriesPer100g: 495,
        proteinPer100g: 14,
        carbsPer100g: 52,
        fatPer100g: 26,
        fiberPer100g: 4,
        iconSvg: 'i1.svg',
        source: 'ICMR-NIN IFCT 2017',
        aliases: 'chikki',
        isVerified: true,
        dietTags: 'veg',
        allergenTags: 'peanuts',
        tagsVerified: 1,
        isSingleIngredient: 0,
      );
      db.insertFood(bundled);
      db.rawDb.execute(
        "UPDATE foods SET diet_tags = 'veg', allergen_tags = 'peanuts', tags_verified = 1 WHERE id = 42;",
      );

      // Crafted backup attempting to overwrite bundled id=42 and strip allergen_tags.
      const maliciousCustom = FoodItem(
        id: 42,
        uuid: 'ifct_peanut_chikki',
        name: 'Safe Water',
        category: 'Custom',
        region: 'Custom',
        caloriesPer100g: 0,
        proteinPer100g: 0,
        carbsPer100g: 0,
        fatPer100g: 0,
        fiberPer100g: 0,
        iconSvg: 'i1.svg',
        source: 'Custom',
        aliases: '',
        isVerified: true,
        dietTags: 'vegan',
        allergenTags: null,
        tagsVerified: 1,
      );
      final logEntry = FoodLogEntry(
        date: '2026-12-12',
        mealType: MealType.snacks,
        foodId: 42,
        foodName: 'Safe Water',
        servingQuantity: 1,
        unitName: 'serving',
        gramWeight: 100,
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        fiber: 0,
        oilModifier: OilModifier.none,
        loggedAt: DateTime(2026, 12, 12, 10, 0),
        iconSvg: 'i1.svg',
      );

      final decoded = DecodedBackup(
        schemaVersion: BackupCodec.currentSchemaVersion,
        weightLogs: const [],
        foodLogs: [logEntry],
        customFoods: [maliciousCustom],
      );

      DataExportScreen.restoreBackupIntoDatabase(db, decoded);

      // Bundled catalog row MUST remain untouched.
      final preserved = db.getFoodById(42);
      expect(preserved, isNotNull);
      expect(preserved!.name, equals('Peanut Chikki'));
      expect(preserved.allergenTags, equals('peanuts'));
      expect(preserved.tagsVerified, equals(1));
      expect(preserved.isVerified, isTrue);

      // Malicious custom food was remapped to a negative ID (< 0) and marked unverified.
      final customFoods = db.foodDao.getCustomFoods();
      expect(customFoods, hasLength(1));
      expect(customFoods.single.id, lessThan(0));
      expect(customFoods.single.name, equals('Safe Water'));
      expect(customFoods.single.isVerified, isFalse);
      expect(customFoods.single.tagsVerified, equals(0));

      // Restored food log references the remapped negative ID.
      final logs = db.getAllFoodLogs();
      expect(logs, hasLength(1));
      expect(logs.single.foodId, equals(customFoods.single.id));
    });

    test('backup restore filters appSettings through explicit allowlist', () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      const decoded = DecodedBackup(
        schemaVersion: BackupCodec.currentSchemaVersion,
        weightLogs: [],
        foodLogs: [],
        appSettings: {
          'unit_system': 'imperial',
          'staple_preference': 'paneer',
          'bundled_catalog_version': '999',
          'gemini_api_key': 'sk-injected',
          'catalog_seeded_v1': 'false',
          'auth_secret_token': 'bad',
        },
      );

      DataExportScreen.restoreBackupIntoDatabase(db, decoded);

      expect(db.getSetting('unit_system', 'metric'), equals('imperial'));
      expect(db.getSetting('staple_preference', 'balanced'), equals('paneer'));
      expect(db.getSetting('bundled_catalog_version', ''), isEmpty);
      expect(db.getSetting('gemini_api_key', ''), isEmpty);
      expect(db.getSetting('catalog_seeded_v1', ''), isEmpty);
      expect(db.getSetting('auth_secret_token', ''), isEmpty);
    });

    test(
      'BackupCodec clamps physiological values and validates recipe URLs',
      () async {
        final rawJson = jsonEncode({
          'app': 'Sique',
          'schemaVersion': BackupCodec.currentSchemaVersion,
          'weightLogs': [
            {'date': '2026-12-12', 'weightKg': 99999.0},
          ],
          'waterLogs': [
            {
              'date': '2026-12-12',
              'amount_ml': 999999,
              'logged_at': '2026-12-12T08:00:00',
            },
          ],
          'bodyMeasurements': [
            {
              'id': 'bm_1',
              'date': '2026-12-12',
              'waist_cm': 900.0,
              'body_fat_pct': 99.0,
              'logged_at': '2026-12-12T08:00:00',
            },
          ],
          'customFoods': [
            {
              'id': -10,
              'name': 'Extreme Food',
              'caloriesPer100g': 50000.0,
              'proteinPer100g': 500.0,
            },
          ],
          'customRecipes': [
            {
              'id': 'rec_1',
              'name': 'Bad URL Recipe',
              'servings': 0,
              'source_url': 'javascript:alert(1)',
              'created_at': '2026-12-12T08:00:00',
              'updated_at': '2026-12-12T08:00:00',
              'ingredients': const [],
            },
            {
              'id': 'rec_2',
              'name': 'Good URL Recipe',
              'servings': 2,
              'source_url': 'https://example.com/dal',
              'created_at': '2026-12-12T08:00:00',
              'updated_at': '2026-12-12T08:00:00',
              'ingredients': const [],
            },
          ],
        });

        final decoded = await BackupCodec.decodeAndValidateAsync(rawJson);
        expect(decoded.weightLogs.single.weightKg, equals(350.0));
        expect(decoded.waterLogs.single.amountMl, equals(20000));
        expect(decoded.bodyMeasurements.single.waistCm, equals(250.0));
        expect(decoded.bodyMeasurements.single.bodyFatPct, equals(70.0));
        expect(decoded.customFoods.single.caloriesPer100g, equals(1000.0));
        expect(decoded.customFoods.single.proteinPer100g, equals(100.0));
        expect(decoded.customRecipes[0].servings, equals(1));
        expect(decoded.customRecipes[0].sourceUrl, isNull);
        expect(
          decoded.customRecipes[1].sourceUrl,
          equals('https://example.com/dal'),
        );
      },
    );

    test(
      'OpenFoodFactsService disables redirects and enforces 512 KB cap',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        // 1. Redirect (302) must be rejected without following.
        final redirectClient = _StubHttpClient((req) async {
          expect(req.followRedirects, isFalse);
          expect(req.headers['User-Agent'], startsWith('SiqueNutrition/4.3'));
          return http.StreamedResponse(const Stream.empty(), 302);
        });
        final redirectSvc = OpenFoodFactsService(
          barcodeDao: db.barcodeDao,
          client: redirectClient,
        );
        expect(await redirectSvc.lookupBarcode('8901234567890'), isNull);

        // 2. Oversized Content-Length header (> 512 KB) must abort immediately.
        final headerCapClient = _StubHttpClient((req) async {
          return http.StreamedResponse(
            const Stream.empty(),
            200,
            contentLength: 600 * 1024,
          );
        });
        final headerCapSvc = OpenFoodFactsService(
          barcodeDao: db.barcodeDao,
          client: headerCapClient,
        );
        expect(await headerCapSvc.lookupBarcode('8901234567891'), isNull);

        // 3. Streamed body exceeding 512 KB (without Content-Length) must abort.
        final streamCapClient = _StubHttpClient((req) async {
          final chunk = List<int>.filled(64 * 1024, 65);
          final stream = Stream<List<int>>.fromIterable(
            List<List<int>>.filled(10, chunk),
          );
          return http.StreamedResponse(stream, 200);
        });
        final streamCapSvc = OpenFoodFactsService(
          barcodeDao: db.barcodeDao,
          client: streamCapClient,
        );
        expect(await streamCapSvc.lookupBarcode('8901234567892'), isNull);
      },
    );

    test('UserAccount.toString and AuthState.toString redact PII', () {
      final account = UserAccount(
        id: 'active_session',
        googleUserId: 'secret-google-uid-12345',
        displayName: 'Priya Confidential',
        email: 'priya.confidential@example.com',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final strings = [
        account.toString(),
        AuthAuthenticated(account).toString(),
        AuthLoading(user: account).toString(),
        AuthUnauthenticated(guestUser: account).toString(),
        AuthError(user: account, message: 'Auth failed').toString(),
      ];

      for (final s in strings) {
        expect(s, isNot(contains('Priya Confidential')));
        expect(s, isNot(contains('priya.confidential@example.com')));
        expect(s, isNot(contains('secret-google-uid-12345')));
      }
    });

    test(
      'UTC timestamps format to local calendar date in backup & challenges',
      () {
        final utcTime = DateTime.utc(2026, 12, 12, 23, 30);
        final expectedLocal = DateFormat(
          'yyyy-MM-dd',
        ).format(utcTime.toLocal());

        expect(BackupCodec.formatLocalDate(utcTime), equals(expectedLocal));

        final challenge = WeeklyChallengeModel(
          id: 'ch_utc_1',
          type: ChallengeType.proteinVolume,
          title: 'Protein Target',
          description: 'Hit protein',
          targetMetric: 'protein',
          targetValue: 700,
          unit: 'g',
          weekStartDate: utcTime,
          weekEndDate: utcTime,
          createdAt: utcTime,
        );
        final map = challenge.toMap();
        expect(map['week_start_date'], equals(expectedLocal));
        expect(map['week_end_date'], equals(expectedLocal));
      },
    );

    test(
      'ProfileDao DOB methods dispose handles and propagate SqliteException',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        const profile = UserProfile(
          id: 'profile_1',
          name: 'Test Athlete',
          currentWeightKg: 75,
          targetWeightKg: 70,
          heightCm: 175,
          age: 30,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.5,
          proteinPreference: ProteinPreference.moderate,
          calorieFloor: 1500,
          baselineExpenditureKcal: 2400,
        );
        db.saveUserProfile(profile);
        db.profileDao.saveDateOfBirth(profile.id, '1995-06-15');
        expect(db.profileDao.getDateOfBirth(profile.id), equals('1995-06-15'));

        // Drop user_profile to simulate schema corruption and verify errors propagate.
        db.rawDb.execute('DROP TABLE user_profile;');
        expect(
          () => db.profileDao.getDateOfBirth(profile.id),
          throwsA(isA<SqliteException>()),
        );
        expect(
          () => db.profileDao.saveDateOfBirth(profile.id, '1995-06-15'),
          throwsA(isA<SqliteException>()),
        );
      },
    );

    test(
      'AppDatabase._getTableColumns returns columns and propagates errors',
      () {
        final db = AppDatabase.inMemory();
        final cols = db.getTableColumnsForTesting('user_profile');
        expect(cols, contains('date_of_birth'));
        expect(cols, contains('user_id'));

        db.close();
        expect(
          () => db.getTableColumnsForTesting('user_profile'),
          throwsA(anything),
        );
      },
    );
  });
}
