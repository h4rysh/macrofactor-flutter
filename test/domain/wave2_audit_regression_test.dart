import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firestore_user_hydrator.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/domain/algorithms/goal_eta_calculator.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';

void main() {
  test('NutritionalValues assigns totalFiber alias to fiber', () {
    const nv = NutritionalValues(
      totalCalories: 400,
      totalProtein: 30,
      totalCarbs: 40,
      totalFat: 10,
      totalFiber: 12.5,
    );
    expect(nv.fiber, equals(12.5));
    expect(nv.calories, equals(400));
  });

  test('GoalEtaCalculator handles NaN expenditureVariance and rate safely', () {
    final projection = GoalEtaCalculator.compute(
      now: DateTime(2026, 12, 25),
      trendWeightKg: 80.0,
      goalWeightKg: 72.0,
      goalType: 'lose',
      targetRatePctPerWeek: double.nan,
      observedVelocityKgPerWeek: -0.5,
      expenditureKcal: 2400,
      expenditureVariance: double.nan,
    );
    expect(projection.expectedWeeks, isNull);
    expect(projection.atGoal, isFalse);
  });

  test('ProfileDao isolates default_user DOB from other signed-in tenants', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    db.saveUserProfile(
      const UserProfile(
        id: 'default_user',
        name: 'Default',
        currentWeightKg: 75,
        targetWeightKg: 70,
        heightCm: 175,
        age: 30,
        isMale: true,
        goalType: GoalType.fatLoss,
        programMode: ProgramMode.coached,
        weeklyRateOfChangePct: -0.5,
        proteinPreference: ProteinPreference.high,
        calorieFloor: 1500,
        baselineExpenditureKcal: 2200,
      ),
    );
    db.profileDao.saveDateOfBirth(
      'default_user',
      '1996-01-15',
      userId: 'default_user',
    );

    // Signed-in tenant trying to access 'default_user' DOB must be blocked.
    expect(
      db.profileDao.getDateOfBirth('default_user', userId: 'uid_attacker'),
      isNull,
    );
    db.profileDao.saveDateOfBirth(
      'default_user',
      '2000-09-09',
      userId: 'uid_attacker',
    );
    expect(
      db.profileDao.getDateOfBirth('default_user', userId: 'default_user'),
      equals('1996-01-15'),
    );
  });

  test(
    'WaterDao.clearDayWater writes tombstones so hydration does not resurrect cleared entries',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final day = DateTime(2026, 12, 25);
      db.waterDao.logWater(
        500,
        date: day,
        loggedAt: DateTime(2026, 12, 25, 9, 0),
        syncUuid: 'water-uuid-1',
      );
      db.waterDao.clearDayWater(day);

      expect(db.waterDao.getWaterEntriesForDate(day), isEmpty);
      expect(
        db.waterDao.getDeletedWaterSyncUuidsForDate('2026-12-25'),
        contains('water-uuid-1'),
      );

      const snapshot = CloudUserSnapshot(
        dailyLogs: [
          {
            'date': '2026-12-25',
            'waterLogs': [
              {
                'amount_ml': 500,
                'logged_at': '2026-12-25T09:00:00.000',
                'sync_uuid': 'water-uuid-1',
              },
            ],
          },
        ],
      );
      FirestoreUserHydrator.applyCloudSnapshotToDatabase(db, snapshot);
      expect(db.waterDao.getWaterEntriesForDate(day), isEmpty);
    },
  );
}
