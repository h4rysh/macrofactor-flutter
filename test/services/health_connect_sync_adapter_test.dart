import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:sique/data/services/health_connect_sync_adapter.dart';

/// Test double extending [Health] to stub native Google Health Connect behavior.
class FakeHealth extends Health {
  FakeHealth({
    this.mockIsAvailable = true,
    this.mockSdkStatus = HealthConnectSdkStatus.sdkAvailable,
    this.mockHasPermissions = true,
    this.mockRequestAuth = true,
    this.mockDataPoints = const [],
    this.shouldThrow = false,
  });

  bool mockIsAvailable;
  HealthConnectSdkStatus mockSdkStatus;
  bool mockHasPermissions;
  bool mockRequestAuth;
  List<HealthDataPoint> mockDataPoints;
  bool shouldThrow;
  List<HealthDataType>? lastHasPermissionsTypes;
  List<HealthDataType>? lastRequestAuthTypes;

  @override
  Future<void> configure() async {
    if (shouldThrow) throw Exception('Native configuration failure');
  }

  Future<bool?> isHealthDataAvailable() async {
    if (shouldThrow) throw Exception('Native health bridge failure');
    return mockIsAvailable;
  }

  @override
  Future<HealthConnectSdkStatus?> getHealthConnectSdkStatus() async {
    if (shouldThrow) throw Exception('Native SDK status check failure');
    return mockSdkStatus;
  }

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    lastHasPermissionsTypes = List.of(types);
    if (shouldThrow) throw Exception('Native permission inquiry failure');
    return mockHasPermissions;
  }

  @override
  Future<bool> requestAuthorization(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    lastRequestAuthTypes = List.of(types);
    if (shouldThrow) throw Exception('Native authorization request failure');
    return mockRequestAuth;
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
    if (shouldThrow) throw Exception('Native data fetch failure');
    return mockDataPoints;
  }
}

HealthDataPoint createSampleWorkoutPoint({
  required String uuid,
  required String sourceName,
  required String sourceId,
  required DateTime from,
  required DateTime to,
  String? workoutTitle,
  int? burnedCalories,
  HealthWorkoutActivityType activityType =
      HealthWorkoutActivityType.WEIGHTLIFTING,
  Map<String, dynamic>? metadata,
}) {
  final mergedMetadata = <String, dynamic>{
    if (workoutTitle != null) 'title': workoutTitle,
    ...?metadata,
  };

  return HealthDataPoint(
    uuid: uuid,
    value: WorkoutHealthValue(
      workoutActivityType: activityType,
      totalEnergyBurned: burnedCalories,
      totalEnergyBurnedUnit: HealthDataUnit.KILOCALORIE,
    ),
    type: HealthDataType.WORKOUT,
    unit: HealthDataUnit.NO_UNIT,
    dateFrom: from,
    dateTo: to,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'phone_test_device',
    sourceId: sourceId,
    sourceName: sourceName,
    workoutSummary: WorkoutSummary(
      workoutType: 'Strength Training',
      totalDistance: 0,
      totalEnergyBurned: burnedCalories ?? 0,
      totalSteps: 0,
    ),
    metadata: mergedMetadata,
  );
}

HealthDataPoint createSampleWeightPoint({
  required String uuid,
  required double weightKg,
  required DateTime timestamp,
  String sourceName = 'Smart Scale',
}) {
  return HealthDataPoint(
    uuid: uuid,
    value: NumericHealthValue(numericValue: weightKg),
    type: HealthDataType.WEIGHT,
    unit: HealthDataUnit.KILOGRAM,
    dateFrom: timestamp,
    dateTo: timestamp,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'scale_test_device',
    sourceId: 'com.withings.healthmate',
    sourceName: sourceName,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HealthConnectSyncAdapter Platform Guard Tests', () {
    test(
      'returns false / empty when non-Android platform is detected',
      () async {
        final fakeHealth = FakeHealth();
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: false,
        );

        expect(await adapter.isAvailable(), isFalse);
        expect(await adapter.hasPermissions(), isFalse);
        expect(await adapter.requestPermissions(), isFalse);

        final now = DateTime.now();
        final workouts = await adapter.fetchWorkouts(
          startTime: now.subtract(const Duration(days: 7)),
          endTime: now,
        );
        expect(workouts, isEmpty);

        final weights = await adapter.fetchWeights(
          startTime: now.subtract(const Duration(days: 7)),
          endTime: now,
        );
        expect(weights, isEmpty);
      },
    );
  });

  group('HealthConnectSyncAdapter Availability & Permissions', () {
    test(
      'isAvailable returns true when health data available and SDK is installed',
      () async {
        final fakeHealth = FakeHealth(
          mockIsAvailable: true,
          mockSdkStatus: HealthConnectSdkStatus.sdkAvailable,
        );
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        final available = await adapter.isAvailable();
        expect(available, isTrue);
      },
    );

    test(
      'isAvailable returns false when SDK status is unavailable or requires update',
      () async {
        final fakeHealth = FakeHealth(
          mockIsAvailable: true,
          mockSdkStatus: HealthConnectSdkStatus.sdkUnavailable,
        );
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );
        expect(await adapter.isAvailable(), isFalse);

        fakeHealth.mockSdkStatus =
            HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired;
        expect(await adapter.isAvailable(), isFalse);
      },
    );

    test('isAvailable catches exceptions and returns false safely', () async {
      final fakeHealth = FakeHealth(shouldThrow: true);
      final adapter = HealthConnectSyncAdapter(
        health: fakeHealth,
        isAndroidOverride: true,
      );

      expect(await adapter.isAvailable(), isFalse);
    });

    test(
      'hasPermissions returns true only when all permissions are granted',
      () async {
        final fakeHealth = FakeHealth(mockHasPermissions: true);
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        expect(await adapter.hasPermissions(), isTrue);

        fakeHealth.mockHasPermissions = false;
        expect(await adapter.hasPermissions(), isFalse);
      },
    );

    test(
      'requestPermissions delegates to Health and returns authorization status',
      () async {
        final fakeHealth = FakeHealth(mockRequestAuth: true);
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        expect(await adapter.requestPermissions(), isTrue);

        fakeHealth.mockRequestAuth = false;
        expect(await adapter.requestPermissions(), isFalse);
      },
    );

    test(
      'requestPermissions handles native platform errors gracefully',
      () async {
        final fakeHealth = FakeHealth(shouldThrow: true);
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        expect(await adapter.requestPermissions(), isFalse);
      },
    );
  });

  group('HealthConnectSyncAdapter Workout Removal (Play Store Compliance)', () {
    test(
      'fetchWorkouts always returns empty after READ_EXERCISE removal',
      () async {
        final fakeHealth = FakeHealth();
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );
        final now = DateTime.now();
        final workouts = await adapter.fetchWorkouts(
          startTime: now.subtract(const Duration(days: 7)),
          endTime: now,
        );
        expect(workouts, isEmpty);
      },
    );
  });

  group('HealthConnectSyncAdapter Scale Weight Ingestion', () {
    test('returns empty when permissions are missing', () async {
      final fakeHealth = FakeHealth(mockHasPermissions: false);
      final adapter = HealthConnectSyncAdapter(
        health: fakeHealth,
        isAndroidOverride: true,
      );

      final weights = await adapter.fetchWeights(
        startTime: DateTime(2026, 10, 1),
        endTime: DateTime(2026, 10, 17),
      );
      expect(weights, isEmpty);
    });

    test('parses weight data points into ScaleWeightEntry models', () async {
      final timestamp = DateTime(2026, 10, 17, 7, 30);
      final weightPoint = createSampleWeightPoint(
        uuid: 'weight-entry-001',
        weightKg: 82.45,
        timestamp: timestamp,
        sourceName: 'Withings Smart Scale',
      );

      final fakeHealth = FakeHealth(
        mockHasPermissions: true,
        mockDataPoints: [weightPoint],
      );
      final adapter = HealthConnectSyncAdapter(
        health: fakeHealth,
        isAndroidOverride: true,
      );

      final weights = await adapter.fetchWeights(
        startTime: DateTime(2026, 10, 16),
        endTime: DateTime(2026, 10, 18),
      );

      expect(weights.length, equals(1));
      final entry = weights.first;
      expect(entry.date, equals(timestamp));
      expect(entry.weightKg, equals(82.45));
      expect(entry.note, contains('Withings Smart Scale'));
      expect(entry.source, equals('health_connect'));
    });

    test('handles exceptions during weight retrieval gracefully', () async {
      final fakeHealth = FakeHealth(
        mockHasPermissions: true,
        shouldThrow: true,
      );
      final adapter = HealthConnectSyncAdapter(
        health: fakeHealth,
        isAndroidOverride: true,
      );

      final weights = await adapter.fetchWeights(
        startTime: DateTime(2026, 10, 1),
        endTime: DateTime(2026, 10, 17),
      );
      expect(weights, isEmpty);
    });
  });

  group('HealthConnectSyncAdapter Sleep & Workout Removal & Daily Steps Range', () {
    test(
      'permissions exclude SLEEP_SESSION and WORKOUT and include WEIGHT, STEPS',
      () async {
        final fakeHealth = FakeHealth();
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        await adapter.hasPermissions();
        expect(
          fakeHealth.lastHasPermissionsTypes,
          isNot(contains(HealthDataType.SLEEP_SESSION)),
        );
        expect(
          fakeHealth.lastHasPermissionsTypes,
          isNot(contains(HealthDataType.WORKOUT)),
        );
        expect(
          fakeHealth.lastHasPermissionsTypes,
          containsAll([HealthDataType.WEIGHT, HealthDataType.STEPS]),
        );

        await adapter.requestPermissions();
        expect(
          fakeHealth.lastRequestAuthTypes,
          isNot(contains(HealthDataType.SLEEP_SESSION)),
        );
        expect(
          fakeHealth.lastRequestAuthTypes,
          isNot(contains(HealthDataType.WORKOUT)),
        );
        expect(
          fakeHealth.lastRequestAuthTypes,
          containsAll([HealthDataType.WEIGHT, HealthDataType.STEPS]),
        );
      },
    );

    test(
      'fetchDailyStepsRange returns per-day steps and dominant stepSource without double-counting sources',
      () async {
        final day1 = DateTime(2026, 10, 15, 9, 0);
        final day2 = DateTime(2026, 10, 16, 10, 0);
        final stepPoints = [
          HealthDataPoint(
            uuid: 'steps-1',
            value: NumericHealthValue(numericValue: 3200),
            type: HealthDataType.STEPS,
            unit: HealthDataUnit.COUNT,
            dateFrom: day1,
            dateTo: day1.add(const Duration(hours: 2)),
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: 'phone_1',
            sourceId: 'com.google.android.apps.fitness',
            sourceName: 'Google Fit',
          ),
          HealthDataPoint(
            uuid: 'steps-2',
            value: NumericHealthValue(numericValue: 2800),
            type: HealthDataType.STEPS,
            unit: HealthDataUnit.COUNT,
            dateFrom: day1.add(const Duration(hours: 5)),
            dateTo: day1.add(const Duration(hours: 7)),
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: 'phone_1',
            sourceId: 'com.google.android.apps.fitness',
            sourceName: 'Google Fit',
          ),
          HealthDataPoint(
            uuid: 'steps-3',
            value: NumericHealthValue(numericValue: 7800),
            type: HealthDataType.STEPS,
            unit: HealthDataUnit.COUNT,
            dateFrom: day2,
            dateTo: day2.add(const Duration(hours: 4)),
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: 'watch_1',
            sourceId: 'com.fitbit.FitbitMobile',
            sourceName: 'Pixel Watch',
          ),
          HealthDataPoint(
            uuid: 'steps-4',
            value: NumericHealthValue(numericValue: 4100),
            type: HealthDataType.STEPS,
            unit: HealthDataUnit.COUNT,
            dateFrom: day2,
            dateTo: day2.add(const Duration(hours: 4)),
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: 'phone_1',
            sourceId: 'com.google.android.apps.fitness',
            sourceName: 'Google Fit',
          ),
        ];

        final fakeHealth = FakeHealth(mockDataPoints: stepPoints);
        final adapter = HealthConnectSyncAdapter(
          health: fakeHealth,
          isAndroidOverride: true,
        );

        final result = await adapter.fetchDailyStepsRange(
          startTime: DateTime(2026, 10, 15),
          endTime: DateTime(2026, 10, 16, 23, 59),
        );

        expect(
          result['2026-10-15'],
          equals((steps: 6000, stepSource: 'Google Fit')),
        );
        expect(
          result['2026-10-16'],
          equals((steps: 7800, stepSource: 'Pixel Watch')),
        );
      },
    );
  });
}
