import 'package:meta/meta.dart';
import 'dart:developer' as developer;

import 'package:sqlite3/common.dart';

/// Persisted daily biometric record (currently daily step count and pedometer source).
///
/// Active workout energy (`active_kcal`) is intentionally excluded from this table
/// and computed on read from `workout_sessions`.
@immutable
class DailyBiometricsEntry {
  const DailyBiometricsEntry({
    required this.date,
    this.userId = 'default_user',
    this.steps,
    this.stepSource,
    required this.updatedAt,
  });

  final String date; // YYYY-MM-DD
  final String userId;
  final int? steps;
  final String? stepSource;
  final DateTime updatedAt;

  factory DailyBiometricsEntry.fromRow(Row row) {
    return DailyBiometricsEntry(
      date: row['date'] as String,
      userId: row['user_id'] as String? ?? 'default_user',
      steps: (row['steps'] as num?)?.toInt(),
      stepSource: row['step_source'] as String?,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'date': date,
        'steps': steps,
        'step_source': stepSource,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory DailyBiometricsEntry.fromMap(Map<String, dynamic> map) {
    return DailyBiometricsEntry(
      date: map['date'] as String,
      userId: map['user_id'] as String? ?? 'default_user',
      steps: (map['steps'] as num?)?.toInt(),
      stepSource: map['step_source'] as String?,
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyBiometricsEntry &&
          runtimeType == other.runtimeType &&
          date == other.date &&
          userId == other.userId &&
          steps == other.steps &&
          stepSource == other.stepSource &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(date, userId, steps, stepSource, updatedAt);
}

/// Data Access Object managing `daily_biometrics` with multi-tenant `user_id` isolation.
class BiometricsDao {
  BiometricsDao(
    this._db, {
    this.userId = 'default_user',
    String Function()? userIdProvider,
  }) : _userIdProvider = userIdProvider;

  final CommonDatabase _db;
  String userId;
  String Function()? _userIdProvider;

  set userIdProvider(String Function()? provider) => _userIdProvider = provider;

  /// Active tenant user id for multi-tenant data scoping.
  String get effectiveUserId =>
      _userIdProvider != null ? _userIdProvider!() : userId;

  /// Inserts or updates daily steps and pedometer source for `(user_id, date)`.
  void upsertDailySteps(
    String date,
    int? steps, {
    String? stepSource = 'health_connect',
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final stmt = _db.prepare('''
      INSERT INTO daily_biometrics (user_id, date, steps, step_source, updated_at)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(user_id, date) DO UPDATE SET
        steps = excluded.steps,
        step_source = excluded.step_source,
        updated_at = excluded.updated_at;
    ''');
    try {
      stmt.execute([uid, date, steps, stepSource, nowIso]);
    } finally {
      stmt.dispose();
    }
  }

  /// Atomically upserts multiple daily step entries scoped to `user_id`.
  void upsertDailyStepsBatch(
    List<({String date, int? steps, String? stepSource})> entries, {
    String? userId,
    bool manageTransaction = true,
  }) {
    if (entries.isEmpty) return;
    final uid = userId ?? effectiveUserId;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    if (manageTransaction) {
      _db.execute('BEGIN TRANSACTION;');
    }
    try {
      final stmt = _db.prepare('''
        INSERT INTO daily_biometrics (user_id, date, steps, step_source, updated_at)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(user_id, date) DO UPDATE SET
          steps = excluded.steps,
          step_source = excluded.step_source,
          updated_at = excluded.updated_at;
      ''');
      try {
        for (final entry in entries) {
          stmt.execute([
            uid,
            entry.date,
            entry.steps,
            entry.stepSource,
            nowIso,
          ]);
        }
      } finally {
        stmt.dispose();
      }
      if (manageTransaction) {
        _db.execute('COMMIT;');
      }
    } catch (_) {
      if (manageTransaction) {
        try {
          _db.execute('ROLLBACK;');
        } catch (rbErr, rbSt) {
          developer.log(
            'ROLLBACK failed in BiometricsDao',
            name: 'BiometricsDao',
            error: rbErr,
            stackTrace: rbSt,
          );
        }
      }
      rethrow;
    }
  }

  /// Retrieves the daily biometrics entry for [date], or `null` if none exists.
  DailyBiometricsEntry? getDailySteps(String date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT user_id, date, steps, step_source, updated_at
      FROM daily_biometrics
      WHERE user_id = ? AND date = ?
      LIMIT 1;
    ''');
    try {
      final rows = stmt.select([uid, date]);
      if (rows.isEmpty) return null;
      return DailyBiometricsEntry.fromRow(rows.first);
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves daily biometric entries within `[startDate, endDate]` ordered chronologically.
  List<DailyBiometricsEntry> getStepsRange(
    String startDate,
    String endDate, {
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT user_id, date, steps, step_source, updated_at
      FROM daily_biometrics
      WHERE user_id = ? AND date >= ? AND date <= ?
      ORDER BY date ASC;
    ''');
    try {
      final rows = stmt.select([uid, startDate, endDate]);
      return rows.map(DailyBiometricsEntry.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Returns distinct non-null `step_source` identifiers for the tenant,
  /// optionally constrained to `[startDate, endDate]`.
  List<String> getDistinctStepSources({
    String? startDate,
    String? endDate,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final where = <String>[
      'user_id = ?',
      'step_source IS NOT NULL',
      if (startDate != null) 'date >= ?',
      if (endDate != null) 'date <= ?',
    ];
    final args = <Object?>[
      uid,
      if (startDate != null) startDate,
      if (endDate != null) endDate,
    ];
    final stmt = _db.prepare('''
      SELECT DISTINCT step_source
      FROM daily_biometrics
      WHERE ${where.join(' AND ')}
      ORDER BY step_source ASC;
    ''');
    try {
      final rows = stmt.select(args);
      return rows
          .map((r) => r['step_source'] as String)
          .where((s) => s.isNotEmpty)
          .toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Deletes all `daily_biometrics` rows belonging to the tenant.
  void deleteUserData({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare(
      'DELETE FROM daily_biometrics WHERE user_id = ?;',
    );
    try {
      stmt.execute([uid]);
    } finally {
      stmt.dispose();
    }
  }
}
