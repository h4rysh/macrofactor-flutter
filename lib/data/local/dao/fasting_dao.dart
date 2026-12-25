import 'dart:developer' as developer;

import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sqlite3/common.dart';

/// Data Access Object managing intermittent fasting sessions with tenant scoping.
class FastingDao {
  FastingDao(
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

  /// Starts a new fasting session. Cancels/completes any currently active session first.
  void startFast(FastingSession session, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final nowStr = DateTime.now().toIso8601String();

    _db.execute('BEGIN TRANSACTION;');
    try {
      // Conclude any existing active fast
      final cancelStmt = _db.prepare('''
        UPDATE fasting_sessions
        SET state = CASE
              WHEN ? >= target_end_time THEN 'completed'
              ELSE 'broken_early'
            END,
            actual_end_time = ?
        WHERE user_id = ? AND state = 'active';
      ''');
      try {
        cancelStmt.execute([nowStr, nowStr, uid]);
      } finally {
        cancelStmt.dispose();
      }

      // Insert new active fast
      final stmt = _db.prepare('''
        INSERT INTO fasting_sessions (
          id, user_id, protocol, start_time, target_end_time, actual_end_time, state, notes
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
      ''');

      try {
        stmt.execute([
          session.id,
          uid,
          session.protocol.name,
          session.startTime.toIso8601String(),
          session.targetEndTime.toIso8601String(),
          session.actualEndTime?.toIso8601String(),
          session.state,
          session.notes,
        ]);
      } finally {
        stmt.dispose();
      }
      _db.execute('COMMIT;');
    } catch (_) {
      try {
        _db.execute('ROLLBACK;');
      } catch (rbErr, rbSt) {
        developer.log(
          'ROLLBACK failed in FastingDao',
          name: 'FastingDao',
          error: rbErr,
          stackTrace: rbSt,
        );
      }
      rethrow;
    }
  }

  /// Retrieves the currently active fasting session, or null if no active fast.
  FastingSession? getActiveFast({String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT * FROM fasting_sessions
      WHERE user_id = ? AND state = 'active'
      ORDER BY start_time DESC LIMIT 1;
    ''');

    try {
      final rows = stmt.select([uid]);
      if (rows.isEmpty) return null;
      return FastingSession.fromRow(rows.first);
    } finally {
      stmt.dispose();
    }
  }

  /// Inserts or updates a historical/restored fasting session idempotently.
  void upsertFastingSession(FastingSession session, {String? userId}) {
    final uid = userId ?? effectiveUserId;

    final stmt = _db.prepare('''
      INSERT INTO fasting_sessions (
        id, user_id, protocol, start_time, target_end_time, actual_end_time, state, notes
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        protocol = excluded.protocol,
        start_time = excluded.start_time,
        target_end_time = excluded.target_end_time,
        actual_end_time = excluded.actual_end_time,
        state = excluded.state,
        notes = excluded.notes
      WHERE fasting_sessions.user_id = excluded.user_id;
    ''');

    try {
      stmt.execute([
        session.id,
        uid,
        session.protocol.name,
        session.startTime.toIso8601String(),
        session.targetEndTime.toIso8601String(),
        session.actualEndTime?.toIso8601String(),
        session.state,
        session.notes,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Ends an active fasting session.
  void endFast(
    String id, {
    bool completed = true,
    DateTime? endTime,
    String? userId,
  }) {
    final uid = userId ?? effectiveUserId;
    final actualEnd = endTime ?? DateTime.now();
    final stmt = _db.prepare('''
      UPDATE fasting_sessions
      SET state = ?, actual_end_time = ?
      WHERE id = ? AND user_id = ?;
    ''');

    try {
      stmt.execute([
        completed ? 'completed' : 'broken_early',
        actualEnd.toIso8601String(),
        id,
        uid
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves fasting sessions whose local start date matches [dateStr] (`YYYY-MM-DD`).
  List<FastingSession> getFastsForDate(String dateStr, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final target = DateTime.tryParse(dateStr);
    if (target == null) return const [];
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final prevStr = fmt(target.subtract(const Duration(days: 1)));
    final nextStr = fmt(target.add(const Duration(days: 1)));
    final stmt = _db.prepare('''
      SELECT * FROM fasting_sessions
      WHERE user_id = ? AND substr(start_time, 1, 10) BETWEEN ? AND ?
      ORDER BY start_time ASC;
    ''');
    try {
      final rows = stmt.select([uid, prevStr, nextStr]);
      return rows
          .map(FastingSession.fromRow)
          .where((s) => fmt(s.startTime.toLocal()) == dateStr)
          .toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves recent fasting sessions. Pass `limit: null` for all rows.
  List<FastingSession> getRecentFasts({int? limit = 14, String? userId}) {
    final uid = userId ?? effectiveUserId;
    final sql = limit != null
        ? '''
      SELECT * FROM fasting_sessions
      WHERE user_id = ?
      ORDER BY start_time DESC LIMIT ?;
    '''
        : '''
      SELECT * FROM fasting_sessions
      WHERE user_id = ?
      ORDER BY start_time DESC;
    ''';
    final stmt = _db.prepare(sql);

    try {
      final rows =
          limit != null ? stmt.select([uid, limit]) : stmt.select([uid]);
      return rows.map(FastingSession.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }
}
