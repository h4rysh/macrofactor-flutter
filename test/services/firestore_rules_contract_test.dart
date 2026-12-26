import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Parses the `hasOnly([...])` field allow-list inside a named validator
/// function in `firestore.rules`.
Set<String> _extractHasOnlyKeys(String rules, String functionName) {
  final fnStart = rules.indexOf('function $functionName(');
  if (fnStart == -1) {
    throw StateError(
      'Validator function $functionName not found in firestore.rules',
    );
  }
  final hasOnlyStart = rules.indexOf('hasOnly([', fnStart);
  if (hasOnlyStart == -1) {
    throw StateError('hasOnly([...]) not found inside $functionName');
  }
  final hasOnlyEnd = rules.indexOf('])', hasOnlyStart);
  final block = rules.substring(hasOnlyStart, hasOnlyEnd);
  return RegExp(r"'([^']+)'").allMatches(block).map((m) => m.group(1)!).toSet();
}

void main() {
  late String rules;

  setUpAll(() {
    rules = File('firestore.rules').readAsStringSync();
  });

  group('Firestore rules <-> client schema contract', () {
    test('retains default deny catch-all rule', () {
      expect(rules, contains('match /{document=**}'));
      expect(rules, contains('allow read, write: if false;'));
    });

    test('isValidUserRoot allows every key from buildRootDocumentMap', () {
      final allowed = _extractHasOnlyKeys(rules, 'isValidUserRoot');
      final payload = FirestoreUserRepository.buildRootDocumentMap(
        profile: null,
        settings: const {'theme_mode': 'dark'},
        activeProgram: null,
        onboardingCompleted: true,
        updatedAt: '2026-12-26T00:00:00Z',
      );
      expect(payload.keys.toSet().difference(allowed), isEmpty);
    });

    test('isValidDailyLog allows every key from buildDailyBucketMap', () {
      final allowed = _extractHasOnlyKeys(rules, 'isValidDailyLog');
      final payload = FirestoreUserRepository.buildDailyBucketMap(
        dateStr: '2026-12-26',
        foodLogs: const [],
        waterLogs: const [],
        dayComplete: true,
        dayNote: 'Steady day',
        steps: 8000,
        stepSource: 'health_connect',
        fastingSessions: const [],
        workouts: const [],
        updatedAt: '2026-12-26T00:00:00Z',
      );
      expect(payload.keys.toSet().difference(allowed), isEmpty);
    });

    test('isValidWeightLog allows every key from BackupCodec.weightToMap', () {
      final allowed = _extractHasOnlyKeys(rules, 'isValidWeightLog');
      final entry = ScaleWeightEntry(
        date: DateTime(2026, 12, 26),
        weightKg: 70.5,
        source: 'manual',
      );
      final payload = {
        ...BackupCodec.weightToMap(entry),
        'updatedAt': '2026-12-26T00:00:00Z',
      };
      expect(payload.keys.toSet().difference(allowed), isEmpty);
    });

    test(
      'isValidMicroGoal allows every key from micro_goals write payload',
      () {
        final allowed = _extractHasOnlyKeys(rules, 'isValidMicroGoal');
        final payload = {
          'nutrientId': 1,
          'target': 25.0,
          'updatedAt': '2026-12-26T00:00:00Z',
        };
        expect(payload.keys.toSet().difference(allowed), isEmpty);
      },
    );

    test(
      'isValidBodyMeasurement allows every key from BodyMeasurementEntry.toMap',
      () {
        final allowed = _extractHasOnlyKeys(rules, 'isValidBodyMeasurement');
        final entry = BodyMeasurementEntry(
          id: 'bm_1',
          userId: 'uid_1',
          date: DateTime(2026, 12, 26),
          waistCm: 80.0,
          loggedAt: DateTime(2026, 12, 26),
        );
        final payload = {
          ...entry.toMap(),
          'user_id': 'uid_1',
          'updatedAt': '2026-12-26T00:00:00Z',
        };
        expect(payload.keys.toSet().difference(allowed), isEmpty);
      },
    );

    test('isValidCheckIn allows every key from CoachingCheckIn.toJson', () {
      final allowed = _extractHasOnlyKeys(rules, 'isValidCheckIn');
      final checkIn = CoachingCheckIn(
        id: 'ci_1',
        checkInDate: DateTime(2026, 12, 26),
        previousCalories: 2000,
        recommendedCalories: 1900,
        expenditureKcal: 2400,
        weightTrendKg: 70.0,
        isAccepted: true,
        statusNote: 'On track',
        createdAt: DateTime(2026, 12, 26),
      );
      final payload = {
        ...checkIn.toJson(),
        'updatedAt': '2026-12-26T00:00:00Z',
      };
      expect(payload.keys.toSet().difference(allowed), isEmpty);
    });

    test(
      'isValidWeeklyChallenge allows every key from WeeklyChallengeModel.toMap',
      () {
        final allowed = _extractHasOnlyKeys(rules, 'isValidWeeklyChallenge');
        final ch = WeeklyChallengeModel(
          id: 'ch_1',
          userId: 'uid_1',
          type: ChallengeType.proteinAnchor,
          title: 'Protein Streak',
          description: 'Hit protein target 4 days.',
          targetMetric: 'protein_g',
          targetValue: 4,
          currentValue: 1,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: DateTime(2026, 12, 21),
          weekEndDate: DateTime(2026, 12, 27),
          createdAt: DateTime(2026, 12, 21),
        );
        final payload = {
          ...ch.toMap(),
          'user_id': 'uid_1',
          'updatedAt': '2026-12-26T00:00:00Z',
        };
        expect(payload.keys.toSet().difference(allowed), isEmpty);
      },
    );

    test(
      'isValidCustomRecipe allows every key from BackupCodec.recipeToMap',
      () {
        final allowed = _extractHasOnlyKeys(rules, 'isValidCustomRecipe');
        final recipe = CustomRecipe(
          id: 'rec_1',
          userId: 'uid_1',
          name: 'Dal Tadka',
          servings: 2,
          totalWeightG: 400,
          createdAt: DateTime(2026, 12, 26),
          updatedAt: DateTime(2026, 12, 26),
          ingredients: const [],
        );
        final payload = {
          ...BackupCodec.recipeToMap(recipe),
          'user_id': 'uid_1',
          'updatedAt': '2026-12-26T00:00:00Z',
        };
        expect(payload.keys.toSet().difference(allowed), isEmpty);
      },
    );

    test('isValidCustomFood allows every key from BackupCodec.foodToMap', () {
      final allowed = _extractHasOnlyKeys(rules, 'isValidCustomFood');
      const food = FoodItem(
        id: -1,
        uuid: 'food-uuid-1',
        name: 'Homemade Paneer',
        category: 'Dairy',
        region: 'Pan-Indian',
        caloriesPer100g: 265,
        proteinPer100g: 18,
        carbsPer100g: 3,
        fatPer100g: 20,
        fiberPer100g: 0,
        iconSvg: 'i1.svg',
        source: 'user_custom',
        aliases: '',
      );
      final payload = {
        ...BackupCodec.foodToMap(food),
        'updatedAt': '2026-12-26T00:00:00Z',
      };
      expect(payload.keys.toSet().difference(allowed), isEmpty);
    });

    test(
      'isValidRepeatItem allows every key from BackupCodec.repeatItemToMap',
      () {
        final allowed = _extractHasOnlyKeys(rules, 'isValidRepeatItem');
        const item = RepeatItemRecord(
          id: 'rep_1',
          foodId: 1,
          foodName: 'Filter Coffee',
          mealType: 'breakfast',
          hour: 8,
          servingQuantity: 1,
          unitName: '1 Cup',
          gramWeight: 150,
          calories: 90,
          protein: 3,
          carbs: 10,
          fat: 4,
          fiber: 0,
          activeDaysMask: 127,
          isActive: true,
          createdAt: '2026-12-26T00:00:00Z',
        );
        final payload = {
          ...BackupCodec.repeatItemToMap(item),
          'user_id': 'uid_1',
          'updatedAt': '2026-12-26T00:00:00Z',
        };
        expect(payload.keys.toSet().difference(allowed), isEmpty);
      },
    );
  });
}
