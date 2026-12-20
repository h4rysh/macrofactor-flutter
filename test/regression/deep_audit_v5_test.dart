import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';

void main() {
  test(
    'DEEP-11: keto reconciliation respects <= 35g carb cap on high calories',
    () {
      final target = MacroAllocationService.computeDayMacros(
        calories: 3400,
        weightKg: 80,
        style: MacroProgramStyle.keto,
        proteinPref: ProteinPreference.moderate,
      );

      expect(target.carbsGrams, lessThanOrEqualTo(35.0));
      expect(
        (target.proteinGrams * 4 +
                target.fatGrams * 9 +
                target.carbsGrams * 4 -
                3400)
            .abs(),
        lessThanOrEqualTo(9.0),
      );
    },
  );

  test(
    'DEEP-11: calculateDailyAverageCalories guards NaN expenditure and huge floor',
    () {
      const profile = UserProfile(
        id: 'u1',
        name: 'Test',
        age: 28,
        heightCm: 175,
        currentWeightKg: 75,
        targetWeightKg: 75,
        isMale: true,
        goalType: GoalType.maintenance,
        weeklyRateOfChangePct: 0.0,
        programMode: ProgramMode.coached,
        proteinPreference: ProteinPreference.moderate,
        baselineExpenditureKcal: 2200.0,
        reverseDietPacing: 'moderate',
        calorieFloor: 9000.0,
      );

      final avg = MacroAllocationService.calculateDailyAverageCalories(
        expenditureKcal: double.nan,
        profile: profile,
        previousAvgCalories: 2000.0,
      );
      expect(avg.isFinite, isTrue);
      expect(avg, inInclusiveRange(800.0, 6500.0));
    },
  );
}
