import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/recipe_models.dart';

void main() {
  group('DayIntakeClassifier & summaries', () {
    test(
      'computeTrailingBaselineKcal filters invalid values and caps at 14 days',
      () {
        expect(DayIntakeClassifier.computeTrailingBaselineKcal([]), isNull);
        expect(
          DayIntakeClassifier.computeTrailingBaselineKcal([
            0,
            -100,
            double.nan,
            double.infinity,
          ]),
          isNull,
        );

        final intakes = [1000.0, 1000.0, for (var i = 0; i < 14; i++) 2000.0];
        expect(
          DayIntakeClassifier.computeTrailingBaselineKcal(intakes),
          closeTo(2000.0, 0.001),
        );
      },
    );

    test(
      'classifyDay covers today, explicit override, fasts, and wildcards',
      () {
        expect(
          DayIntakeClassifier.classifyDay(loggedCalories: 1500, isToday: true),
          DayIntakeClassification.unlogged,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 1500,
            isToday: true,
            explicitDayComplete: true,
          ),
          DayIntakeClassification.completeLogged,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 900,
            explicitDayComplete: false,
          ),
          DayIntakeClassification.partialLogSuspect,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 0,
            explicitDayComplete: false,
          ),
          DayIntakeClassification.unlogged,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 600,
            hasWildcardLowCalChallenge: true,
            wildcardCalorieCap: 800,
          ),
          DayIntakeClassification.wildcardChallengeDay,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 1200,
            hasWildcardLowCalChallenge: true,
            wildcardCalorieCap: 800,
            mealSlotCount: 2,
            trailingBaselineKcal: 2000,
          ),
          DayIntakeClassification.completeLogged,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 0,
            hasWildcardFastChallenge: true,
            overlappingFastHours: 18,
            isFastCompleted: true,
          ),
          DayIntakeClassification.wildcardChallengeDay,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 0,
            hasExtendedFastOverlap: true,
            isFastCompleted: true,
          ),
          DayIntakeClassification.intentionalFast,
        );
        expect(
          DayIntakeClassifier.classifyDay(
            loggedCalories: 0,
            hasExtendedFastOverlap: true,
            isFastCompleted: false,
          ),
          DayIntakeClassification.unlogged,
        );
        expect(
          DayIntakeClassifier.classifyDay(loggedCalories: 0),
          DayIntakeClassification.unlogged,
        );
      },
    );

    test('classifyDay covers baseline heuristics and cold-start fallback', () {
      expect(
        DayIntakeClassifier.classifyDay(
          loggedCalories: 500,
          mealSlotCount: 1,
          trailingBaselineKcal: 2000,
        ),
        DayIntakeClassification.partialLogSuspect,
      );
      expect(
        DayIntakeClassifier.classifyDay(
          loggedCalories: 200,
          mealSlotCount: 2,
          trailingBaselineKcal: 2000,
        ),
        DayIntakeClassification.partialLogSuspect,
      );
      expect(
        DayIntakeClassifier.classifyDay(
          loggedCalories: 1200,
          mealSlotCount: 2,
          trailingBaselineKcal: 2000,
        ),
        DayIntakeClassification.completeLogged,
      );
      expect(
        DayIntakeClassifier.classifyDay(
          loggedCalories: 900,
          mealSlotCount: 1,
          trailingBaselineKcal: 2000,
        ),
        DayIntakeClassification.completeLogged,
      );
      expect(
        DayIntakeClassifier.classifyDay(
          loggedCalories: 750,
          mealSlotCount: 1,
          trailingBaselineKcal: 2000,
        ),
        DayIntakeClassification.partialLogSuspect,
      );
      expect(
        DayIntakeClassifier.classifyDay(loggedCalories: 300, foodEntryCount: 1),
        DayIntakeClassification.partialLogSuspect,
      );
      expect(
        DayIntakeClassifier.classifyDay(loggedCalories: 600, foodEntryCount: 1),
        DayIntakeClassification.completeLogged,
      );
    });

    test('buildExclusionReason formats all branches cleanly', () {
      expect(
        DayIntakeClassifier.buildExclusionReason(
          loggedCalories: 450,
          mealCount: 1,
          explicitDayComplete: false,
        ),
        'Marked incomplete (450 kcal)',
      );
      expect(
        DayIntakeClassifier.buildExclusionReason(
          loggedCalories: 450,
          mealCount: 1,
          trailingBaselineKcal: 2100,
        ),
        'Logged 450 kcal (1 meal) vs ~2100 kcal avg',
      );
      expect(
        DayIntakeClassifier.buildExclusionReason(
          loggedCalories: 650,
          mealCount: 2,
        ),
        'Logged 650 kcal (2 meals)',
      );
    });

    test(
      'ExcludedDayRecord and ExpenditureDriverSummary getters & equality',
      () {
        const r1 = ExcludedDayRecord(
          date: '2026-05-01',
          loggedKcal: 400,
          mealCount: 1,
          reason: 'Logged 400 kcal (1 meal)',
        );
        const r2 = ExcludedDayRecord(
          date: '2026-05-01',
          loggedKcal: 400,
          mealCount: 1,
          reason: 'Logged 400 kcal (1 meal)',
        );
        expect(r1, r2);
        expect(r1.hashCode, r2.hashCode);

        const empty = ExpenditureDriverSummary.empty();
        expect(empty.excludedDaysLabel, '0 days excluded');
        expect(empty.activeCalibratedDays, 0);

        const s1 = ExpenditureDriverSummary(
          excludedPartialDays: [r1],
          totalLoggedDays: 10,
          completeLoggedDays: 7,
          intentionalFastDays: 1,
          wildcardChallengeDays: 1,
          unloggedDays: 2,
          meanLoggedIntakeKcal: 2050,
        );
        const s2 = ExpenditureDriverSummary(
          excludedPartialDays: [r2],
          totalLoggedDays: 10,
          completeLoggedDays: 7,
          intentionalFastDays: 1,
          wildcardChallengeDays: 1,
          unloggedDays: 2,
          meanLoggedIntakeKcal: 2050,
        );
        expect(s1.partialSuspectDaysCount, 1);
        expect(s1.activeCalibratedDays, 9);
        expect(s1.excludedDaysLabel, '1 day excluded');
        expect(s1, s2);
        expect(s1.hashCode, s2.hashCode);
      },
    );
  });

  group('recipe_models', () {
    test('VolumetricDensity classifies low, medium, and high density', () {
      expect(VolumetricDensity.fromCaloriesPer100g(80), VolumetricDensity.low);
      expect(
        VolumetricDensity.fromCaloriesPer100g(180),
        VolumetricDensity.medium,
      );
      expect(
        VolumetricDensity.fromCaloriesPer100g(320),
        VolumetricDensity.high,
      );
    });

    test('RecipeIngredient copyWith and equality', () {
      const ing = RecipeIngredient(
        id: 'i1',
        recipeId: 'r1',
        foodId: 10,
        foodName: 'Paneer',
        servingQuantity: 1,
        unitName: '100g',
        gramWeight: 100,
        calories: 265,
        protein: 18,
        carbs: 3.4,
        fat: 20,
        fiber: 0,
      );
      final same = ing.copyWith();
      final changed = ing.copyWith(servingQuantity: 2, gramWeight: 200);
      expect(ing, same);
      expect(ing.hashCode, same.hashCode);
      expect(ing, isNot(changed));
      expect(changed.gramWeight, 200);
    });

    test(
      'CustomRecipe totals, weight fallback, density, and virtual FoodItem',
      () {
        final now = DateTime(2026, 5, 1);
        final base = CustomRecipe(
          id: 'rec_1',
          userId: 'u1',
          name: 'Protein Shake',
          servings: 0, // safeServings => 1
          createdAt: now,
          updatedAt: now,
          ingredients: const [
            RecipeIngredient(
              id: 'i1',
              recipeId: 'rec_1',
              foodId: 1,
              foodName: 'Whey',
              servingQuantity: 1,
              unitName: 'scoop',
              gramWeight: 30,
              calories: 120,
              protein: 24,
              carbs: 3,
              fat: 1.5,
              fiber: 0,
            ),
            RecipeIngredient(
              id: 'i2',
              recipeId: 'rec_1',
              foodId: 2,
              foodName: 'Milk',
              servingQuantity: 1,
              unitName: 'cup',
              gramWeight: 250,
              calories: 150,
              protein: 8,
              carbs: 12,
              fat: 8,
              fiber: 0,
            ),
          ],
        );

        expect(base.safeServings, 1);
        expect(base.totalCalories, 270);
        expect(base.totalProtein, 32);
        expect(base.totalCarbs, 15);
        expect(base.totalFat, 9.5);
        expect(base.totalFiber, 0);
        expect(base.computedWeightG, 280);
        expect(base.caloriesPerServing, 270);
        expect(base.proteinPerServing, 32);
        expect(base.carbsPerServing, 15);
        expect(base.fatPerServing, 9.5);
        expect(base.fiberPerServing, 0);
        expect(base.gramsPerServing, 280);
        expect(base.density, VolumetricDensity.low);

        final withWeights = base.copyWith(
          totalWeightG: 300,
          cookedWeightG: 260,
        );
        expect(withWeights.computedWeightG, 260);
        expect(base.copyWith(totalWeightG: 300).computedWeightG, 300);

        final emptyFallback = base.copyWith(ingredients: const [], servings: 2);
        expect(emptyFallback.computedWeightG, 200);

        final food = base.toVirtualFoodItem();
        expect(food.id, isNegative);
        expect(food.name, 'Protein Shake');
        expect(food.portionUnits, hasLength(1));
        expect(food.portionUnits.first.unitName, contains('280g'));
      },
    );

    test('BarcodeFoodProduct displayTitle, density, and toFoodItem()', () {
      final now = DateTime(2026, 5, 1);
      final withBrand = BarcodeFoodProduct(
        barcode: '890123456',
        foodName: 'Greek Yogurt',
        brandName: 'Epigamia',
        servingSizeG: 90,
        caloriesPer100g: 95,
        proteinPer100g: 10,
        carbsPer100g: 6,
        fatPer100g: 3,
        fiberPer100g: 0,
        cachedAt: now,
      );
      expect(withBrand.displayTitle, 'Greek Yogurt (Epigamia)');
      expect(withBrand.density, VolumetricDensity.low);
      final item = withBrand.toFoodItem();
      expect(item.portionUnits, hasLength(2));
      expect(item.portionUnits.first.gramWeight, 90);

      final noBrand = BarcodeFoodProduct(
        barcode: '890999',
        foodName: 'Oats',
        servingSizeG: 0,
        caloriesPer100g: 380,
        proteinPer100g: 13,
        carbsPer100g: 67,
        fatPer100g: 7,
        fiberPer100g: 10,
        cachedAt: now,
      );
      expect(noBrand.displayTitle, 'Oats');
      expect(noBrand.density, VolumetricDensity.high);
      expect(noBrand.toFoodItem().portionUnits.first.gramWeight, 100);
    });

    test('NutrientDefinition and DailyMicronutrientIntake helpers', () {
      const both = NutrientDefinition(
        id: 1,
        slug: 'iron',
        displayName: 'Iron',
        category: 'Mineral',
        unit: 'mg',
        defaultRdaMale: 8,
        defaultRdaFemale: 18,
        upperTolerableLimit: 45,
      );
      expect(both.targetForSex(isFemale: false), 8);
      expect(both.targetForSex(isFemale: true), 18);

      const maleOnly = NutrientDefinition(
        id: 2,
        slug: 'x',
        displayName: 'X',
        category: 'Vitamin',
        unit: 'mg',
        defaultRdaMale: 10,
      );
      expect(maleOnly.targetForSex(isFemale: true), 10);

      const intake = DailyMicronutrientIntake(
        definition: both,
        consumedAmount: 50,
        targetAmount: 18,
      );
      expect(intake.percentOfRda, closeTo(277.77, 0.1));
      expect(intake.exceedsUpperLimit, isTrue);

      const zeroTarget = DailyMicronutrientIntake(
        definition: maleOnly,
        consumedAmount: 10,
        targetAmount: 0,
      );
      expect(zeroTarget.percentOfRda, 0);
      expect(zeroTarget.exceedsUpperLimit, isFalse);
    });
  });

  group('BodyMeasurementEntry', () {
    test('calculates ratios safely and handles invalid values', () {
      final entry = BodyMeasurementEntry(
        id: 'm1',
        date: DateTime(2026, 5, 3),
        waistCm: 80,
        hipsCm: 95,
        chestCm: 100,
        neckCm: 38,
        bicepsCm: 34,
        thighCm: 56,
        bodyFatPct: 16.5,
        loggedAt: DateTime(2026, 5, 3, 7, 30),
      );
      expect(entry.dateString, '2026-05-03');
      expect(entry.waistToHeightRatio(175), closeTo(80 / 175, 0.0001));
      expect(entry.waistToHeightRatio(0), isNull);
      expect(entry.waistToHeightRatio(double.nan), isNull);
      expect(entry.waistToHipRatio, closeTo(80 / 95, 0.0001));

      final invalid = entry.copyWith(waistCm: 0, hipsCm: double.infinity);
      expect(invalid.waistToHeightRatio(175), isNull);
      expect(invalid.waistToHipRatio, isNull);

      final map = entry.toMap();
      expect(map['id'], 'm1');
      expect(map['date'], '2026-05-03');
      expect(map['waist_cm'], 80);

      final copy = entry.copyWith();
      expect(copy, entry);
      expect(copy.hashCode, entry.hashCode);
    });
  });

  group('expenditure_models', () {
    test('DailyExpenditureInput and ExpenditureState copyWith & equality', () {
      final d = DateTime(2026, 5, 1);
      final in1 = DailyExpenditureInput(
        date: d,
        scaleWeightKg: 75.0,
        loggedIntakeKcal: 2100.0,
      );
      final in2 = DailyExpenditureInput(
        date: d,
        scaleWeightKg: 75.0,
        loggedIntakeKcal: 2100.0,
      );
      expect(in1, in2);
      expect(in1.hashCode, in2.hashCode);

      final s1 = ExpenditureState(
        date: d,
        expenditureKcal: 2400,
        trendWeightKg: 75.0,
        variance: 1200,
        weightVariance: 0.25,
        crossCovariance: 2.0,
        confidence: 0.85,
        isPaused: false,
        unloggedDaysInWindow: 1,
      );
      expect(s1.consecutiveMissingDays, 1);
      expect(s1.lastObservationDate, d);

      final s2 = s1.copyWith();
      expect(s1, s2);
      expect(s1.hashCode, s2.hashCode);

      final s3 = s1.copyWith(isPaused: true, expenditureKcal: 2350);
      expect(s3.isPaused, isTrue);
      expect(s3.expenditureKcal, 2350);
      expect(s1, isNot(s3));
    });
  });
}
