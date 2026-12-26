import 'dart:math' as math;

import 'package:sique/domain/algorithms/bmr_tdee_calculator.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/models/expenditure_models.dart';

export 'package:sique/domain/models/expenditure_models.dart'
    show DailyExpenditureInput, ExpenditureState;

export 'package:sique/domain/algorithms/day_intake_classifier.dart'
    show DayIntakeClassification, ExcludedDayRecord, ExpenditureDriverSummary;

export 'package:sique/domain/algorithms/goal_eta_calculator.dart'
    show GoalEtaCalculator, GoalEtaProjection, LinearEtaEstimate;

/// Multi-modal daily observation for [ExpenditureKalmanV5].
class DailyExpenditureInputV5 extends DailyExpenditureInput {
  const DailyExpenditureInputV5({
    required super.date,
    super.scaleWeightKg,
    super.loggedIntakeKcal,
    super.isLogged = true,
    super.isDayComplete = true,
    this.workoutLoadKcal = 0.0,
    this.hasWorkoutOnDay = false,
    this.sodiumMg,
    this.hadExtendedFast = false,
    this.isPartialLog = false,
    this.classification,
    this.steps,
    this.stepSource,
  });

  /// Workout energy expenditure in kcal for this day (0.0 if rest day).
  final double workoutLoadKcal;

  /// Whether at least one workout session occurred on this day.
  final bool hasWorkoutOnDay;

  /// Coverage-validated sodium intake in mg (null if <60% coverage or unlogged).
  final double? sodiumMg;

  /// Whether an active or recently ended fast (>=18h) touched day t or t-1.
  final bool hadExtendedFast;

  /// Whether this day's food log is suspected to be partial/incomplete.
  final bool isPartialLog;

  /// Optional autonomous intake classification for this day.
  final DayIntakeClassification? classification;

  /// Daily step count from Health Connect / pedometer (null if unavailable).
  final int? steps;

  /// Pedometer data source identifier (e.g. 'health_connect', 'samsung_health').
  final String? stepSource;
}

/// 2-Dimensional Multi-Modal Adaptive Kalman Expenditure Filter (V5).
///
/// Fuses:
/// 1. Constrained Training-Volume Prior Drift from WorkoutDao (7d vs 21d delta,
///    beta_comp = 0.60, +/-120 kcal clamp, detraining vs unlogged guard).
/// 2. Heteroscedastic observation noise R_t in [0.36, 1.25] kg^2 driven by
///    lag-1 sodium spikes and >=18h fasts.
/// 3. Katch-McArdle + Mifflin-St Jeor BMR blending when bodyFatPct is available.
class ExpenditureKalmanV5 {
  ExpenditureKalmanV5({
    required double initialExpenditureKcal,
    double? initialWeightKg,
    this.bmrKcal,
    this.sigmaW0 = 0.5,
    this.sigmaE0 = 300.0,
    this.qW = 0.0016,
    this.qE = 100.0,
    this.rBase = 0.36,
    this.huberSigma = 3.0,
    this.kcalPerKg = 7700.0,
    this.unloggedIntakeCv = 0.15,
    this.pauseThresholdDays = 3,
    this.enableStepPrior = false,
  }) : assert(
         initialExpenditureKcal > 0,
         'Initial expenditure must be positive',
       ),
       _expenditureKcal = initialExpenditureKcal,
       _weightKg = initialWeightKg ?? 0.0,
       _pWW = sigmaW0 * sigmaW0,
       _pEE = sigmaE0 * sigmaE0,
       _pWE = 0.0,
       _baselineExpenditure = initialExpenditureKcal;

  static const double rMax = 1.25;
  static const double trainingCompensationBeta = 0.60;
  static const double trainingDriftThresholdKcal = 75.0;
  static const double maxTrainingDriftKcal = 120.0;
  static const int stepRecentWindowDays = 7;
  static const int stepBaselineWindowDays = 21;
  static const int minRecentStepDays = 5;
  static const int minBaselineStepDays = 10;
  static const double stepDeltaThreshold = 1200.0;
  static const double maxStepDriftKcalPerDay = 6.0;
  static const double maxStepQeScaleBonus = 0.8;

  final double? bmrKcal;
  final double sigmaW0;
  final double sigmaE0;
  final double qW;
  final double qE;
  final double rBase;
  final double huberSigma;
  final double kcalPerKg;
  final double unloggedIntakeCv;
  final int pauseThresholdDays;
  final bool enableStepPrior;
  final double _baselineExpenditure;

  double _weightKg;
  double _expenditureKcal;
  double _pWW;
  double _pWE;
  double _pEE;

  final List<double> _loggedIntakeHistory14 = [];
  final List<bool> _trailingAdherence7 = [];
  final List<double> _workoutLoadHistory21 = [];
  final List<bool> _workoutActiveHistory14 = [];
  final List<double> _sodiumHistory14 = [];
  final List<int?> _stepsHistory21 = [];
  double? _prevSodiumMg;
  String? _prevStepSource;
  double _lastMuStepKcal = 0.0;
  double _lastQeStepExtra = 0.0;
  bool _isPaused = false;
  bool _lastIsComplete = true;
  DateTime? _lastDate;

  ExpenditureState get currentState => _buildState(
    _lastDate ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    isComplete: _lastIsComplete,
  );

  double get expenditureKcal => _expenditureKcal;
  double get weightKg => _weightKg;
  double get variance => _pEE;
  bool get isPaused => _isPaused;
  double get lastMuStepKcal => _lastMuStepKcal;
  double get lastQeStepExtra => _lastQeStepExtra;
  int get stepsBaselineLength => _stepsHistory21.length;

  double get effectiveBmr {
    if (bmrKcal != null && bmrKcal! > 0) return bmrKcal!;
    if (_weightKg > 0.0) return _weightKg * 20.0;
    return _baselineExpenditure / 1.5;
  }

  double get minExpenditureBound => 0.8 * effectiveBmr;
  double get maxExpenditureBound => 2.5 * effectiveBmr;

  /// Computes a blended Katch-McArdle + Mifflin-St Jeor BMR when BF% is known.
  static double? computeBlendedBmr({
    required double weightKg,
    required double heightCm,
    required int age,
    required bool isMale,
    double? bodyFatPct,
  }) {
    return BmrCalculator.blended(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      isMale: isMale,
      bodyFatPct: bodyFatPct,
    );
  }

  /// Processes a single calendar day observation sequentially.
  ExpenditureState processDay(DailyExpenditureInputV5 input) {
    _lastDate = input.date;
    _lastIsComplete = input.isDayComplete;

    // 1. Cold start bootstrap if weight uninitialized (skip measurement update
    //    on the same observation so posterior variance stays at rBase).
    final incomingWeight = input.scaleWeightKg;
    var didBootstrapWeight = false;
    if (_weightKg == 0.0 &&
        incomingWeight != null &&
        incomingWeight.isFinite &&
        incomingWeight > 0.0) {
      _weightKg = incomingWeight;
      _pWW = rBase;
      didBootstrapWeight = true;
    }

    // 2. Trailing 7-day adherence window update (complete days only so morning
    //    weigh-ins before breakfast never prematurely pause the filter).
    final isPartial =
        input.isPartialLog ||
        input.classification == DayIntakeClassification.partialLogSuspect;
    final effectiveIsLogged = !isPartial && input.isLogged;
    if (input.isDayComplete) {
      _trailingAdherence7.add(effectiveIsLogged);
      if (_trailingAdherence7.length > 7) {
        _trailingAdherence7.removeAt(0);
      }
      final unloggedCount7 = _trailingAdherence7
          .where((logged) => !logged)
          .length;
      _isPaused = unloggedCount7 > pauseThresholdDays;
    }

    // 3. Compute heteroscedastic observation noise R_t (lag-1 sodium)
    final effectiveR = _computeHeteroscedasticR(input);

    // 4. Measurement update step (Scale weight observation, skipping bootstrap day)
    if (!didBootstrapWeight &&
        incomingWeight != null &&
        incomingWeight.isFinite &&
        incomingWeight > 0.0 &&
        _weightKg > 0.0) {
      _performMeasurementUpdate(incomingWeight, effectiveR);
    }

    // 5. Incomplete day gating (skip prior drift & intake time-update until day completes)
    if (!input.isDayComplete) {
      _lastMuStepKcal = 0.0;
      _lastQeStepExtra = 0.0;
      return _buildState(input.date, isComplete: false);
    }

    // 6. Training-volume tracking & constrained prior drift (complete days only)
    final double deltaLoad = _updateTrainingBuffersAndDelta(
      workoutLoadKcal: input.workoutLoadKcal,
      hasWorkout: input.hasWorkoutOnDay,
    );
    if (!_isPaused && deltaLoad.abs() > trainingDriftThresholdKcal) {
      final hasRecentWorkout = _workoutActiveHistory14.any((w) => w);
      if (deltaLoad > 0 || hasRecentWorkout) {
        final rawDrift = (1.0 - trainingCompensationBeta) * deltaLoad;
        final clampedDrift = rawDrift.clamp(
          -maxTrainingDriftKcal,
          maxTrainingDriftKcal,
        );
        _expenditureKcal = (_expenditureKcal + (clampedDrift / 7.0)).clamp(
          minExpenditureBound,
          maxExpenditureBound,
        );
      }
    }

    // 7. Complete day: compute effective intake & record history.
    // Partial-log days are masked as unlogged (rolling mean imputed + extra
    // intake uncertainty in stepQw) so incomplete logs never distort TDEE.
    // Intentional extended fasts with 0 kcal stay active with 0.0 intake.
    final double rollingMean = _computeRollingMeanIntake();
    final double rawIntake = input.loggedIntakeKcal ?? 0.0;
    final double intakeKcal = rawIntake.isFinite ? rawIntake : 0.0;
    final isIntentionalFastZeroIntake =
        effectiveIsLogged &&
        intakeKcal <= 0.0 &&
        (input.classification == DayIntakeClassification.intentionalFast ||
            input.hadExtendedFast);

    final double effectiveIntake;
    final bool isUnloggedDay;
    if (effectiveIsLogged && intakeKcal > 0.0) {
      effectiveIntake = intakeKcal;
      isUnloggedDay = false;
      if (input.classification !=
          DayIntakeClassification.wildcardChallengeDay) {
        _loggedIntakeHistory14.add(effectiveIntake);
        if (_loggedIntakeHistory14.length > 14) {
          _loggedIntakeHistory14.removeAt(0);
        }
      }
    } else if (isIntentionalFastZeroIntake) {
      effectiveIntake = 0.0;
      isUnloggedDay = false;
    } else {
      effectiveIntake = rollingMean;
      isUnloggedDay = true;
    }

    final posteriorToday = _buildState(input.date, isComplete: true);

    // 8. Time update (physics prediction) to t+1 with training-block qE scaling
    //    and feature-flagged Bayesian step-informed NEAT prior.
    final qEScale = deltaLoad.abs() > trainingDriftThresholdKcal
        ? 1.0 + math.min(1.5, deltaLoad.abs() / 200.0)
        : 1.0;

    final stepPrior = _computeStepPriorUpdate(
      steps: input.steps,
      stepSource: input.stepSource,
      workoutLoadDelta: deltaLoad,
    );
    _lastMuStepKcal = stepPrior.muStepKcal;
    _lastQeStepExtra = stepPrior.qEStepExtra;

    _performTimeUpdate(
      effectiveIntakeKcal: effectiveIntake,
      isUnlogged: isUnloggedDay,
      meanIntake: rollingMean,
      qEScale: qEScale,
      muStepKcal: stepPrior.muStepKcal,
      qEStepExtra: stepPrior.qEStepExtra,
    );

    return posteriorToday;
  }

  ({double muStepKcal, double qEStepExtra}) _computeStepPriorUpdate({
    required int? steps,
    required String? stepSource,
    required double workoutLoadDelta,
  }) {
    final normalizedSource =
        (stepSource != null && stepSource.trim().isNotEmpty)
        ? stepSource.trim()
        : null;
    if (normalizedSource != null &&
        _prevStepSource != null &&
        normalizedSource != _prevStepSource) {
      _stepsHistory21.clear();
    }
    if (normalizedSource != null) {
      _prevStepSource = normalizedSource;
    }

    final validSteps = (steps != null && steps >= 0) ? steps : null;
    _stepsHistory21.add(validSteps);
    if (_stepsHistory21.length > stepBaselineWindowDays) {
      _stepsHistory21.removeAt(0);
    }

    if (!enableStepPrior || _isPaused) {
      return (muStepKcal: 0.0, qEStepExtra: 0.0);
    }

    final recentStart = math.max(
      0,
      _stepsHistory21.length - stepRecentWindowDays,
    );
    final recent7 = _stepsHistory21
        .sublist(recentStart)
        .whereType<int>()
        .toList(growable: false);
    final baseline21 = _stepsHistory21.whereType<int>().toList(growable: false);

    if (recent7.length < minRecentStepDays ||
        baseline21.length < minBaselineStepDays) {
      return (muStepKcal: 0.0, qEStepExtra: 0.0);
    }

    final avg7 = recent7.reduce((a, b) => a + b) / recent7.length;
    final avg21 = baseline21.reduce((a, b) => a + b) / baseline21.length;
    final deltaSteps = avg7 - avg21;

    if (deltaSteps.abs() <= stepDeltaThreshold) {
      return (muStepKcal: 0.0, qEStepExtra: 0.0);
    }

    final refWeightKg = _weightKg > 0.0 ? _weightKg : 70.0;
    final rawMu =
        (deltaSteps / 1000.0) * 28.0 * (refWeightKg / 70.0) * 0.35 / 7.0;
    var muStep = rawMu.clamp(-maxStepDriftKcalPerDay, maxStepDriftKcalPerDay);
    if (workoutLoadDelta.abs() > trainingDriftThresholdKcal &&
        (workoutLoadDelta * deltaSteps) > 0.0) {
      muStep *= 0.5;
    }

    final qEStepExtra =
        qE * (deltaSteps.abs() / 4000.0).clamp(0.0, maxStepQeScaleBonus);

    return (muStepKcal: muStep, qEStepExtra: qEStepExtra);
  }

  double _updateTrainingBuffersAndDelta({
    required double workoutLoadKcal,
    required bool hasWorkout,
  }) {
    final safeWorkoutLoad = workoutLoadKcal.isFinite
        ? math.max(0.0, workoutLoadKcal)
        : 0.0;
    _workoutLoadHistory21.add(safeWorkoutLoad);
    if (_workoutLoadHistory21.length > 21) {
      _workoutLoadHistory21.removeAt(0);
    }
    _workoutActiveHistory14.add(hasWorkout);
    if (_workoutActiveHistory14.length > 14) {
      _workoutActiveHistory14.removeAt(0);
    }
    if (_workoutLoadHistory21.length < 7) return 0.0;

    final avg21 =
        _workoutLoadHistory21.reduce((a, b) => a + b) /
        _workoutLoadHistory21.length;
    final last7 = _workoutLoadHistory21.sublist(
      _workoutLoadHistory21.length - 7,
    );
    final avg7 = last7.reduce((a, b) => a + b) / last7.length;
    if (avg21 == 0.0 && avg7 == 0.0) return 0.0;
    return avg7 - avg21;
  }

  double _computeHeteroscedasticR(DailyExpenditureInputV5 input) {
    var mSodium = 1.0;
    // Use lag-1 sodium (yesterday's intake) because dietary sodium water
    // retention manifests on the following morning's weigh-in.
    final prevNa = _prevSodiumMg;
    final curNa = input.sodiumMg;
    if (prevNa != null && prevNa > 0) {
      final double naThreshold;
      if (_sodiumHistory14.length >= 5) {
        final sorted = List<double>.from(_sodiumHistory14)..sort();
        final median = sorted[sorted.length ~/ 2];
        naThreshold = math.max(median * 1.4, 2800.0);
      } else {
        naThreshold = 3200.0;
      }
      if (prevNa > naThreshold) {
        mSodium = 1.60;
      }
    }
    if (input.isDayComplete) {
      if (curNa != null && curNa > 0) {
        _sodiumHistory14.add(curNa);
        if (_sodiumHistory14.length > 14) _sodiumHistory14.removeAt(0);
      }
      _prevSodiumMg = curNa;
    }

    final mFast = input.hadExtendedFast ? 1.50 : 1.0;
    return (rBase * mSodium * mFast).clamp(rBase, rMax);
  }

  void _performMeasurementUpdate(double scaleWeightKg, double effectiveR) {
    if (!scaleWeightKg.isFinite ||
        scaleWeightKg <= 0.0 ||
        !effectiveR.isFinite) {
      return;
    }
    final innovation = scaleWeightKg - _weightKg;
    if (!innovation.isFinite) return;
    final sVar = math.max(_pWW + effectiveR, 1e-9);
    final sigmaS = math.sqrt(sVar);

    final tau = huberSigma * sigmaS;
    final clippedInnovation = innovation.clamp(-tau, tau);
    final absInnov = innovation.abs();
    final psi = absInnov > 1e-9 ? (clippedInnovation.abs() / absInnov) : 1.0;

    final kW = _pWW / sVar;
    final kE = _pWE / sVar;
    final priorPww = _pWW;
    final priorPwe = _pWE;
    final priorPee = _pEE;

    if (!_isPaused) {
      _weightKg += kW * clippedInnovation;
      _expenditureKcal += kE * clippedInnovation;
      _expenditureKcal = _expenditureKcal.clamp(
        minExpenditureBound,
        maxExpenditureBound,
      );

      final oneMinusPsiKw = 1.0 - (psi * kW);
      _pWW =
          (oneMinusPsiKw * oneMinusPsiKw * priorPww) +
          (psi * kW * psi * kW * effectiveR);
      _pWE =
          (oneMinusPsiKw * priorPwe) -
          (psi * kE * (oneMinusPsiKw * priorPww - psi * kW * effectiveR));
      _pEE = priorPee - (psi * (2.0 - psi) * (kE * priorPwe));
    } else {
      _weightKg += kW * clippedInnovation;
      final oneMinusPsiKw = 1.0 - (psi * kW);
      _pWW =
          (oneMinusPsiKw * oneMinusPsiKw * priorPww) +
          (psi * kW * psi * kW * effectiveR);
      _pWE = oneMinusPsiKw * priorPwe;
    }

    _regularizeCovariance();
  }

  void _performTimeUpdate({
    required double effectiveIntakeKcal,
    required bool isUnlogged,
    required double meanIntake,
    required double qEScale,
    double muStepKcal = 0.0,
    double qEStepExtra = 0.0,
  }) {
    final gamma = 1.0 / kcalPerKg;
    final stepQe = (qE * qEScale) + qEStepExtra;

    if (_weightKg > 0.0) {
      final double stepQw;
      if (isUnlogged) {
        final intakeUncertaintyKg = (unloggedIntakeCv * meanIntake) / kcalPerKg;
        stepQw = qW + (intakeUncertaintyKg * intakeUncertaintyKg);
      } else {
        stepQw = qW;
      }

      _weightKg = _weightKg + gamma * (effectiveIntakeKcal - _expenditureKcal);

      final pWWNext =
          _pWW - (2.0 * gamma * _pWE) + (gamma * gamma * _pEE) + stepQw;
      final pWENext = _pWE - (gamma * _pEE);
      final pEENext = _pEE + stepQe;

      _pWW = pWWNext;
      _pWE = pWENext;
      _pEE = pEENext;
    } else {
      _pEE = _pEE + stepQe;
    }

    if (muStepKcal != 0.0) {
      _expenditureKcal = (_expenditureKcal + muStepKcal).clamp(
        minExpenditureBound,
        maxExpenditureBound,
      );
    }

    _regularizeCovariance();
  }

  double _computeRollingMeanIntake() {
    if (_loggedIntakeHistory14.isNotEmpty) {
      final sum = _loggedIntakeHistory14.reduce((a, b) => a + b);
      return sum / _loggedIntakeHistory14.length;
    }
    return _baselineExpenditure;
  }

  void _regularizeCovariance() {
    _pWW = math.max(_pWW, 1e-6);
    _pEE = math.max(_pEE, 1.0);
    final maxCov = 0.999 * math.sqrt(_pWW * _pEE);
    _pWE = _pWE.clamp(-maxCov, maxCov);
  }

  ExpenditureState _buildState(DateTime date, {required bool isComplete}) {
    final sigmaE = math.sqrt(_pEE);
    final baseConfidence = (1.0 - (sigmaE / (sigmaE + 150.0))).clamp(0.1, 0.99);
    final finalConfidence = _isPaused
        ? (baseConfidence * 0.75).clamp(0.1, 0.90)
        : baseConfidence;

    return ExpenditureState(
      date: date,
      expenditureKcal: _expenditureKcal.clamp(
        minExpenditureBound,
        maxExpenditureBound,
      ),
      trendWeightKg: _weightKg,
      variance: _pEE,
      weightVariance: _pWW,
      crossCovariance: _pWE,
      confidence: finalConfidence,
      isPaused: _isPaused,
      unloggedDaysInWindow: _trailingAdherence7
          .where((logged) => !logged)
          .length,
      isDayComplete: isComplete,
    );
  }
}
