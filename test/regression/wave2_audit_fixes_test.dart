import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/utils/backup_crypto.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/services/nutrition_label_ocr_parser.dart';

void main() {
  group('Wave 2 audit regression fixes', () {
    test(
      'BackupCrypto v2 binds header AAD and normalizes trimmed password',
      () async {
        const payload = '{"hello":"sique"}';
        final encrypted = await BackupCrypto.encryptBackup(
          plaintextJson: payload,
          password: '  StrongPass123  ',
          iterations: 200000,
        );
        final envelope = jsonDecode(encrypted) as Map<String, dynamic>;
        expect(envelope['version'], 2);

        final decrypted = await BackupCrypto.decryptBackup(
          envelopeJson: encrypted,
          password: 'StrongPass123',
        );
        expect(decrypted, payload);

        // Tampering an unencrypted header field (iterations) must fail AAD check.
        envelope['iterations'] = 200001;
        expect(
          () => BackupCrypto.decryptBackup(
            envelopeJson: jsonEncode(envelope),
            password: 'StrongPass123',
          ),
          throwsA(isA<BackupCryptoException>()),
        );
      },
    );

    test(
      'Kalman v5 skips Day-1 double update and does not pause on incomplete day',
      () {
        final filter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2200,
          rBase: 0.4,
        );
        final day1 = filter.processDay(
          DailyExpenditureInputV5(
            date: DateTime(2026, 12, 1),
            scaleWeightKg: 75.0,
            loggedIntakeKcal: 0,
            isLogged: false,
            isDayComplete: false,
          ),
        );
        expect(day1.isPaused, isFalse);
        expect(day1.trendWeightKg, closeTo(75.0, 0.001));
        expect(filter.currentState.isDayComplete, isFalse);
      },
    );

    test(
      'MacroAllocationService enforces calorieFloor on customCalories and converges keto',
      () {
        const profile = UserProfile(
          id: 'u1',
          name: 'Test',
          currentWeightKg: 75.0,
          targetWeightKg: 70.0,
          heightCm: 175.0,
          age: 28,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.manual,
          weeklyRateOfChangePct: -0.5,
          proteinPreference: ProteinPreference.moderate,
          calorieFloor: 1200.0,
          baselineExpenditureKcal: 2200.0,
          customCalories: 400.0,
        );
        final cals = MacroAllocationService.calculateDailyAverageCalories(
          profile: profile,
          expenditureKcal: 2200.0,
        );
        expect(cals, 1200.0);

        final keto = MacroAllocationService.computeDayMacros(
          calories: 2100.0,
          weightKg: 75.0,
          style: MacroProgramStyle.keto,
          proteinPref: ProteinPreference.moderate,
        );
        final sum =
            keto.proteinGrams * 4 + keto.fatGrams * 9 + keto.carbsGrams * 4;
        expect((sum - 2100.0).abs(), lessThanOrEqualTo(5.0));
        expect(
          keto.carbsGrams,
          lessThanOrEqualTo(MacroAllocationService.ketoCarbCapGrams),
        );
      },
    );

    test(
      'NutritionLabelOcrParser parses FSSAI parenthetical units & ignores saturated fat',
      () {
        const fssai = '''
Nutrition Information (per 100g)
Energy (kcal) 420
Protein (g) 12.5
Carbohydrate (g) 45
Total Fat (g) 10
Saturated Fat (g) 4
Sodium (mg) 200
''';
        final parsed = NutritionLabelOcrParser.parse(fssai);
        expect(parsed, isNotNull);
        expect(parsed!.caloriesPer100g, closeTo(420.0, 0.5));
        expect(parsed.proteinPer100g, closeTo(12.5, 0.5));
        expect(parsed.carbsPer100g, closeTo(45.0, 0.5));
        expect(parsed.fatPer100g, closeTo(10.0, 0.5));
        expect(parsed.sodiumMgPer100g, closeTo(200.0, 0.5));

        const fssaiKjAndG = '''
Energy (kJ) 1758
Sodium (g) 0.5
''';
        final parsedKj = NutritionLabelOcrParser.parse(fssaiKjAndG);
        expect(parsedKj, isNotNull);
        expect(parsedKj!.caloriesPer100g, closeTo(420.2, 1.0));
        expect(parsedKj.sodiumMgPer100g, closeTo(500.0, 1.0));
      },
    );
  });
}
