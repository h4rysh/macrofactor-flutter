import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

void main() {
  group('ChallengeGenerationService - Deficit-Mined Habit Generation', () {
    final now = DateTime.now();

    test('Generates protein and fiber challenges when both show deficits', () {
      const metrics = MinedDeficitMetrics(
        totalLoggedDays: 7,
        proteinHitDays: 2, // deficit (< 5)
        avgFiberG: 14.5, // deficit (< 22.0)
        produceDays: 5,
        weighInDays: 6,
        avgHydrationMl: 2600,
      );

      final challenges = ChallengeGenerationService.generateWeeklyChallenges(
        metrics: metrics,
        weekStart: now,
        proteinTargetG: 160.0,
      );

      expect(challenges.length, 2);
      expect(challenges[0].type, ChallengeType.proteinAnchor);
      expect(challenges[0].title, contains('160g'));
      expect(challenges[1].type, ChallengeType.fiberBuilder);
    });

    test(
      'Generates produce and weigh-in cadence challenges when protein and fiber are optimal (no hydration)',
      () {
        const metrics = MinedDeficitMetrics(
          totalLoggedDays: 7,
          proteinHitDays: 6,
          avgFiberG: 28.0,
          produceDays: 1, // deficit (< 4)
          weighInDays: 3, // deficit (< 5)
          avgHydrationMl: 1400,
        );

        final challenges = ChallengeGenerationService.generateWeeklyChallenges(
          metrics: metrics,
          weekStart: now,
        );

        expect(challenges.length, 2);
        expect(challenges[0].type, ChallengeType.produceBooster);
        expect(challenges[1].type, ChallengeType.scaleCadence);
        expect(challenges.any((c) => c.type.name == 'hydrationHero'), isFalse);
      },
    );

    test(
      'Fallback: Returns 2 mastery challenges when user meets all deficit thresholds',
      () {
        const metrics = MinedDeficitMetrics(
          totalLoggedDays: 7,
          proteinHitDays: 7,
          avgFiberG: 32.0,
          produceDays: 7,
          weighInDays: 7,
          avgHydrationMl: 3000,
        );

        final challenges = ChallengeGenerationService.generateWeeklyChallenges(
          metrics: metrics,
          weekStart: now,
        );

        expect(challenges.length, 2);
        expect(challenges[0].type, ChallengeType.proteinAnchor);
        expect(challenges[1].type, ChallengeType.produceBooster);
      },
    );
  });

  group('ChallengeGenerationService.suggestFixingFoods diet & allergen safety', () {
    AppDatabase buildTestDbWithFoods() {
      final db = AppDatabase.inMemory();
      db.rawDb.execute('''
        INSERT INTO foods (id, uuid, name, category, region, calories, protein, carbs, fat, fiber, icon_svg, source, diet_tags, allergen_tags, tags_verified, is_single_ingredient) VALUES
          (9001, 'u9001', 'Chicken Breast (Grilled)', 'Meat & Poultry', 'Global', 165.0, 31.0, 0.0, 3.6, 0.0, 'food', 'ICMR_NIN_USDA', '|meat|', '', 1, 1),
          (9002, 'u9002', 'Almonds (Raw)', 'Nuts & Seeds', 'Pan-India', 579.0, 21.0, 21.0, 50.0, 12.5, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '|nuts|', 1, 1),
          (9003, 'u9003', 'Soya Chunks (Raw / Dry)', 'Raw Staples & Legumes', 'Pan-India', 345.0, 52.0, 33.0, 0.5, 13.0, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '|soy|', 1, 1),
          (9004, 'u9004', 'Raw Moong Dal', 'Dals & Lentils', 'Pan-India', 348.0, 24.0, 59.0, 1.2, 8.2, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (9005, 'u9005', 'Paneer (Low Fat)', 'Dairy & Eggs', 'Pan-India', 210.0, 20.0, 3.0, 12.0, 0.0, 'food', 'ICMR_NIN_USDA', '|vegetarian|dairy|', '|dairy|', 1, 1);
      ''');
      db.rawDb.execute('''
        INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default) VALUES
          (9001, '100g', 100.0, 1),
          (9002, '25g handful', 25.0, 1),
          (9003, '40g cup', 40.0, 1),
          (9004, '40g katori', 40.0, 1),
          (9005, '80g block', 80.0, 1);
      ''');
      return db;
    }

    test(
      'Reads user_profile diet & allergies when omitted and excludes meat/dairy/allergens',
      () {
        final db = buildTestDbWithFoods();
        addTearDown(db.close);

        db.profileDao.saveUserProfile(
          const UserProfile(
            id: 'default_user',
            name: 'Vegan Soy-Allergic User',
            currentWeightKg: 70.0,
            targetWeightKg: 66.0,
            heightCm: 172.0,
            age: 29,
            isMale: true,
            goalType: GoalType.fatLoss,
            programMode: ProgramMode.coached,
            weeklyRateOfChangePct: 0.75,
            proteinPreference: ProteinPreference.high,
            calorieFloor: 1500.0,
            baselineExpenditureKcal: 2100.0,
            dietType: 'vegan',
            allergies: {'soy', 'nuts'},
            customCalories: 1800.0,
          ),
        );

        final now = DateTime(2026, 12, 7);
        final proteinChallenge = WeeklyChallengeModel(
          id: 'chk_protein_fallback',
          userId: 'default_user',
          type: ChallengeType.proteinAnchor,
          title: 'Protein Anchor',
          description: 'Hit daily protein goal',
          targetMetric: 'days_hit',
          targetValue: 4.0,
          unit: 'days',
          weekStartDate: now,
          weekEndDate: now.add(const Duration(days: 7)),
          createdAt: now,
        );

        final foods = ChallengeGenerationService.suggestFixingFoods(
          db,
          proteinChallenge,
        );

        // Must exclude Chicken Breast (meat), Paneer (dairy), Soya Chunks (soy), Almonds (nuts).
        expect(foods.map((f) => f.name).toList(), equals(['Raw Moong Dal']));
      },
    );

    test(
      'Returns empty when no fallback candidates are safe for vegan + all-protein-allergen user',
      () {
        final db = buildTestDbWithFoods();
        addTearDown(db.close);

        final now = DateTime(2026, 12, 7);
        final fiberChallenge = WeeklyChallengeModel(
          id: 'chk_fiber_fallback',
          userId: 'default_user',
          type: ChallengeType.fiberBuilder,
          title: 'Fiber Builder',
          description: 'Reach fiber target',
          targetMetric: 'fiber:25',
          targetValue: 4.0,
          unit: 'days',
          weekStartDate: now,
          weekEndDate: now.add(const Duration(days: 7)),
          createdAt: now,
        );

        // Explicit dietType & userAllergies filter out nuts (Almonds) & soy (Soya Chunks), leaving Raw Moong Dal
        final filteredFiber = ChallengeGenerationService.suggestFixingFoods(
          db,
          fiberChallenge,
          dietType: 'vegan',
          userAllergies: {'nuts', 'soy'},
        );
        expect(
          filteredFiber.map((f) => f.name).toList(),
          equals(['Raw Moong Dal']),
        );

        // Vegan + B12 micronutrientFix must return empty rather than unsafe animal foods
        final b12Challenge = WeeklyChallengeModel(
          id: 'chk_b12_fallback',
          userId: 'default_user',
          type: ChallengeType.micronutrientFix,
          title: 'Close B12 Gap',
          description: 'Hit B12 RDA',
          targetMetric: 'micro:7:1.92',
          targetValue: 4.0,
          unit: 'days',
          weekStartDate: now,
          weekEndDate: now.add(const Duration(days: 7)),
          createdAt: now,
        );
        final b12Foods = ChallengeGenerationService.suggestFixingFoods(
          db,
          b12Challenge,
          dietType: 'vegan',
          userAllergies: const {},
        );
        expect(b12Foods, isEmpty);
      },
    );
  });
}
