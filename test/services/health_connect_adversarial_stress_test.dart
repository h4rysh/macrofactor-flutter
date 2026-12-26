import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:sique/data/services/health_connect_sync_adapter.dart';

/// Test double simulating Android Health Connect under adversarial conditions.
class AdversarialFakeHealth extends Health {
  AdversarialFakeHealth({
    this.sdkStatus = HealthConnectSdkStatus.sdkAvailable,
    this.hasPerms = true,
    this.requestAuth = true,
    this.dataPoints = const [],
    this.shouldThrow = false,
    this.errorToThrow,
  });

  HealthConnectSdkStatus sdkStatus;
  bool hasPerms;
  bool requestAuth;
  List<HealthDataPoint> dataPoints;
  bool shouldThrow;
  Object? errorToThrow;

  @override
  Future<void> configure() async {
    if (shouldThrow) throw errorToThrow ?? Exception('Config failed');
  }

  @override
  Future<HealthConnectSdkStatus?> getHealthConnectSdkStatus() async {
    if (shouldThrow) throw errorToThrow ?? Exception('SDK status failed');
    return sdkStatus;
  }

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    if (shouldThrow) throw errorToThrow ?? Exception('Permissions failed');
    return hasPerms;
  }

  @override
  Future<bool> requestAuthorization(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    if (shouldThrow) throw errorToThrow ?? Exception('Auth failed');
    return requestAuth;
  }

  @override
  Future<List<HealthDataPoint>> getHealthDataFromTypes({
    required List<HealthDataType> types,
    Map<HealthDataType, HealthDataUnit>? preferredUnits,
    required DateTime startTime,
    required DateTime endTime,
    List<RecordingMethod> recordingMethodsToFilter = const [],
    int? limit,
  }) async {
    if (shouldThrow) throw errorToThrow ?? Exception('Query failed');
    return dataPoints;
  }
}

HealthDataPoint makeWorkoutPoint({
  String uuid = 'test-uuid-1',
  String sourceName = 'Hevy',
  String sourceId = 'com.hevy.app',
  required DateTime from,
  required DateTime to,
  HealthValue? value,
  int? burnedCalories,
  HealthWorkoutActivityType activityType =
      HealthWorkoutActivityType.WEIGHTLIFTING,
  WorkoutSummary? workoutSummary,
  Map<String, dynamic>? metadata,
}) {
  final healthValue =
      value ??
      WorkoutHealthValue(
        workoutActivityType: activityType,
        totalEnergyBurned: burnedCalories,
        totalEnergyBurnedUnit: HealthDataUnit.KILOCALORIE,
      );

  return HealthDataPoint(
    uuid: uuid,
    value: healthValue,
    type: HealthDataType.WORKOUT,
    unit: HealthDataUnit.NO_UNIT,
    dateFrom: from,
    dateTo: to,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'phone_pixel_9',
    sourceId: sourceId,
    sourceName: sourceName,
    workoutSummary:
        workoutSummary ??
        WorkoutSummary(
          workoutType: 'Strength',
          totalDistance: 0,
          totalEnergyBurned: burnedCalories ?? 0,
          totalSteps: 0,
        ),
    metadata: metadata,
  );
}

HealthDataPoint makeWeightPoint({
  String uuid = 'weight-uuid-1',
  required HealthValue value,
  required DateTime timestamp,
  String sourceName = 'Withings Body+',
  HealthDataType type = HealthDataType.WEIGHT,
}) {
  return HealthDataPoint(
    uuid: uuid,
    value: value,
    type: type,
    unit: HealthDataUnit.KILOGRAM,
    dateFrom: timestamp,
    dateTo: timestamp,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'scale_device_01',
    sourceId: 'com.withings.wscale',
    sourceName: sourceName,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AdversarialFakeHealth fakeHealth;
  late HealthConnectSyncAdapter adapter;

  setUp(() {
    fakeHealth = AdversarialFakeHealth();
    adapter = HealthConnectSyncAdapter(
      health: fakeHealth,
      isAndroidOverride: true,
    );
  });

  group('Category 5: Scale Weight Edge Cases & Filtering', () {
    final t = DateTime(2026, 10, 17, 7, 30);

    test('Negative, zero, and non-numeric weights are skipped', () async {
      fakeHealth.dataPoints = [
        makeWeightPoint(
          uuid: 'w-neg',
          value: NumericHealthValue(numericValue: -75.5),
          timestamp: t,
        ),
        makeWeightPoint(
          uuid: 'w-zero',
          value: NumericHealthValue(numericValue: 0.0),
          timestamp: t,
        ),
        makeWeightPoint(
          uuid: 'w-badtype',
          value: WorkoutHealthValue(
            workoutActivityType: HealthWorkoutActivityType.WEIGHTLIFTING,
          ),
          timestamp: t,
        ),
      ];

      final weights = await adapter.fetchWeights(
        startTime: t.subtract(const Duration(days: 1)),
        endTime: t.add(const Duration(days: 1)),
      );

      expect(weights, isEmpty);
    });

    test('Empty sourceName falls back to "Health Connect" note', () async {
      fakeHealth.dataPoints = [
        makeWeightPoint(
          value: NumericHealthValue(numericValue: 81.2),
          timestamp: t,
          sourceName: '',
        ),
      ];

      final weights = await adapter.fetchWeights(
        startTime: t.subtract(const Duration(days: 1)),
        endTime: t.add(const Duration(days: 1)),
      );

      expect(weights.length, equals(1));
      expect(weights.first.weightKg, equals(81.2));
      expect(weights.first.note, equals('Health Connect'));
    });

    test(
      'Extreme realistic weights (35.0 kg and 350.0 kg) are preserved',
      () async {
        fakeHealth.dataPoints = [
          makeWeightPoint(
            uuid: 'w1',
            value: NumericHealthValue(numericValue: 35.0),
            timestamp: t,
          ),
          makeWeightPoint(
            uuid: 'w2',
            value: NumericHealthValue(numericValue: 350.0),
            timestamp: t.add(const Duration(days: 1)),
          ),
        ];

        final weights = await adapter.fetchWeights(
          startTime: t.subtract(const Duration(days: 1)),
          endTime: t.add(const Duration(days: 2)),
        );

        expect(weights.length, equals(2));
        expect(weights[0].weightKg, equals(35.0));
        expect(weights[1].weightKg, equals(350.0));
      },
    );
  });

  group('Category 7: High-Volume Batch Stress Testing', () {
    test(
      'Stress: 500 scale weights in a single payload parse within milliseconds',
      () async {
        final baseDate = DateTime(2026, 1, 1);
        final batchPoints = List.generate(
          500,
          (i) => makeWeightPoint(
            uuid: 'stress-weight-$i',
            value: NumericHealthValue(numericValue: 70.0 + (i % 20) * 0.5),
            timestamp: baseDate.add(Duration(days: i)),
            sourceName: 'Smart Scale $i',
          ),
        );

        fakeHealth.dataPoints = batchPoints;

        final stopwatch = Stopwatch()..start();
        final weights = await adapter.fetchWeights(
          startTime: baseDate,
          endTime: baseDate.add(const Duration(days: 600)),
        );
        stopwatch.stop();

        expect(weights.length, equals(500));
        expect(stopwatch.elapsedMilliseconds, lessThan(1000));
        expect(weights.first.weightKg, equals(70.0));
      },
    );
  });
}
