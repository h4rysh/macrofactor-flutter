/// Represents a daily input observation for the expenditure Kalman filter.
class DailyExpenditureInput {
  const DailyExpenditureInput({
    required this.date,
    this.scaleWeightKg,
    this.loggedIntakeKcal,
    this.isLogged = true,
    this.isDayComplete = true,
  });

  /// The calendar date of this observation.
  final DateTime date;

  /// Morning scale weight observation in kilograms (null if not weighed).
  final double? scaleWeightKg;

  /// Total calories consumed on this day in kcal (null or 0 if unlogged).
  final double? loggedIntakeKcal;

  /// Whether food logging was performed for this day.
  final bool isLogged;

  /// Whether this day has completed (false for the ongoing current day).
  final bool isDayComplete;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyExpenditureInput &&
          runtimeType == other.runtimeType &&
          date == other.date &&
          scaleWeightKg == other.scaleWeightKg &&
          loggedIntakeKcal == other.loggedIntakeKcal &&
          isLogged == other.isLogged &&
          isDayComplete == other.isDayComplete;

  @override
  int get hashCode =>
      date.hashCode ^
      scaleWeightKg.hashCode ^
      loggedIntakeKcal.hashCode ^
      isLogged.hashCode ^
      isDayComplete.hashCode;
}

/// The posterior state of the expenditure Kalman filter for a given date.
class ExpenditureState {
  const ExpenditureState({
    required this.date,
    required this.expenditureKcal,
    required this.trendWeightKg,
    required this.variance,
    required this.weightVariance,
    required this.crossCovariance,
    required this.confidence,
    required this.isPaused,
    required this.unloggedDaysInWindow,
    this.isDayComplete = true,
  });

  /// Calendar date of this estimate.
  final DateTime date;

  /// Latent daily energy expenditure in kcal/day.
  final double expenditureKcal;

  /// Latent true trend weight in kg.
  final double trendWeightKg;

  /// Expenditure error variance P_EE in (kcal/day)^2.
  final double variance;

  /// Weight error variance P_WW in kg^2.
  final double weightVariance;

  /// Weight-expenditure cross-covariance P_WE in kg * kcal.
  final double crossCovariance;

  /// Normalized statistical confidence score [0.0, 1.0].
  final double confidence;

  /// Whether expenditure updates are paused due to logging gaps.
  final bool isPaused;

  /// Count of unlogged days in the trailing 7-day window.
  final int unloggedDaysInWindow;

  /// Whether the observation date was complete.
  final bool isDayComplete;

  /// Backwards-compatible aliases for existing UI and tests:
  int get consecutiveMissingDays => unloggedDaysInWindow;
  DateTime? get lastObservationDate => date;

  ExpenditureState copyWith({
    DateTime? date,
    double? expenditureKcal,
    double? trendWeightKg,
    double? variance,
    double? weightVariance,
    double? crossCovariance,
    double? confidence,
    bool? isPaused,
    int? unloggedDaysInWindow,
    bool? isDayComplete,
  }) {
    return ExpenditureState(
      date: date ?? this.date,
      expenditureKcal: expenditureKcal ?? this.expenditureKcal,
      trendWeightKg: trendWeightKg ?? this.trendWeightKg,
      variance: variance ?? this.variance,
      weightVariance: weightVariance ?? this.weightVariance,
      crossCovariance: crossCovariance ?? this.crossCovariance,
      confidence: confidence ?? this.confidence,
      isPaused: isPaused ?? this.isPaused,
      unloggedDaysInWindow: unloggedDaysInWindow ?? this.unloggedDaysInWindow,
      isDayComplete: isDayComplete ?? this.isDayComplete,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenditureState &&
          runtimeType == other.runtimeType &&
          date == other.date &&
          expenditureKcal == other.expenditureKcal &&
          trendWeightKg == other.trendWeightKg &&
          variance == other.variance &&
          weightVariance == other.weightVariance &&
          crossCovariance == other.crossCovariance &&
          confidence == other.confidence &&
          isPaused == other.isPaused &&
          unloggedDaysInWindow == other.unloggedDaysInWindow &&
          isDayComplete == other.isDayComplete;

  @override
  int get hashCode =>
      date.hashCode ^
      expenditureKcal.hashCode ^
      trendWeightKg.hashCode ^
      variance.hashCode ^
      weightVariance.hashCode ^
      crossCovariance.hashCode ^
      confidence.hashCode ^
      isPaused.hashCode ^
      unloggedDaysInWindow.hashCode ^
      isDayComplete.hashCode;
}
