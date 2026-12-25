import 'dart:math' as math;

import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sqlite3/common.dart';

final math.Random _waterUuidRng = math.Random.secure();

String _generateWaterSyncUuidV4() {
  final bytes = List<int>.generate(16, (_) => _waterUuidRng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
      '${hex(bytes[4])}${hex(bytes[5])}-'
      '${hex(bytes[6])}${hex(bytes[7])}-'
      '${hex(bytes[8])}${hex(bytes[9])}-'
      '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
}

/// Data Access Object managing hydration tracking with multi-tenant data scoping.
class WaterDao {
  WaterDao(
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

  /// Logs a water entry in ml.
  void logWater(
    int amountMl, {
    DateTime? date,
    DateTime? loggedAt,
    String? userId,
    String? syncUuid,
    DateTime? updatedAt,
  }) {
    if (amountMl <= 0 || amountMl > 10000) return;
    final uid = userId ?? effectiveUserId;
    final now = loggedAt ?? DateTime.now();
    final effectiveDate = date ?? now;
    final dateStr =
        '${effectiveDate.year.toString().padLeft(4, '0')}-${effectiveDate.month.toString().padLeft(2, '0')}-${effectiveDate.day.toString().padLeft(2, '0')}';
    final effectiveUuid = (syncUuid != null && syncUuid.isNotEmpty)
        ? syncUuid
        : _generateWaterSyncUuidV4();
    final effectiveUpdatedAt =
        (updatedAt ?? DateTime.now().toUtc()).toUtc().toIso8601String();

    final stmt = _db.prepare('''
      INSERT INTO water_logs (user_id, date, amount_ml, logged_at, sync_uuid, updated_at, deleted_at)
      VALUES (?, ?, ?, ?, ?, ?, NULL);
    ''');

    try {
      stmt.execute([
        uid,
        dateStr,
        amountMl,
        now.toIso8601String(),
        effectiveUuid,
        effectiveUpdatedAt,
      ]);
    } finally {
      stmt.dispose();
    }
  }

  /// Deletes a single water entry by [id] scoped to tenant (soft-delete tombstone).
  void deleteWaterLog(int id, {String? userId, bool hardDelete = false}) {
    final uid = userId ?? effectiveUserId;
    if (hardDelete) {
      final stmt =
          _db.prepare('DELETE FROM water_logs WHERE id = ? AND user_id = ?;');
      try {
        stmt.execute([id, uid]);
      } finally {
        stmt.dispose();
      }
      return;
    }
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final stmt = _db.prepare('''
      UPDATE water_logs
      SET deleted_at = ?, updated_at = ?
      WHERE id = ? AND user_id = ?;
    ''');
    try {
      stmt.execute([nowIso, nowIso, id, uid]);
    } finally {
      stmt.dispose();
    }
  }

  /// Calculates total water logged in ml for a given calendar date.
  int getDailyWaterMl(DateTime date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final stmt = _db.prepare('''
      SELECT SUM(amount_ml) AS total_ml
      FROM water_logs
      WHERE user_id = ? AND date = ? AND deleted_at IS NULL;
    ''');

    try {
      final rows = stmt.select([uid, dateStr]);
      if (rows.isEmpty || rows.first['total_ml'] == null) return 0;
      return (rows.first['total_ml'] as num).toInt();
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves list of raw water entries for a date.
  List<WaterLog> getWaterEntriesForDate(DateTime date, {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final stmt = _db.prepare('''
      SELECT * FROM water_logs
      WHERE user_id = ? AND date = ? AND deleted_at IS NULL
      ORDER BY logged_at ASC;
    ''');

    try {
      final rows = stmt.select([uid, dateStr]);
      return rows.map(WaterLog.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Retrieves water logs for the tenant ordered chronologically.
  List<WaterLog> getAllWaterLogs({int? limit, String? userId}) {
    final uid = userId ?? effectiveUserId;
    final sql = limit != null && limit > 0
        ? '''
          SELECT * FROM water_logs
          WHERE user_id = ? AND deleted_at IS NULL
          ORDER BY date DESC, logged_at DESC
          LIMIT ?;
        '''
        : '''
          SELECT * FROM water_logs
          WHERE user_id = ? AND deleted_at IS NULL
          ORDER BY date ASC, logged_at ASC;
        ''';
    final stmt = _db.prepare(sql);

    try {
      final rows = limit != null && limit > 0
          ? stmt.select([uid, limit]).reversed
          : stmt.select([uid]);
      return rows.map(WaterLog.fromRow).toList();
    } finally {
      stmt.dispose();
    }
  }

  /// Returns soft-deleted water sync UUIDs for [dateStr] so pull-before-push
  /// hydration does not resurrect offline-deleted water logs.
  Set<String> getDeletedWaterSyncUuidsForDate(String dateStr,
      {String? userId}) {
    final uid = userId ?? effectiveUserId;
    final stmt = _db.prepare('''
      SELECT sync_uuid FROM water_logs
      WHERE user_id = ? AND date = ? AND deleted_at IS NOT NULL AND sync_uuid IS NOT NULL
        AND sync_uuid NOT IN (
          SELECT sync_uuid FROM water_logs
          WHERE user_id = ? AND date = ? AND deleted_at IS NULL AND sync_uuid IS NOT NULL
        );
    ''');
    try {
      final rows = stmt.select([uid, dateStr, uid, dateStr]);
      return {
        for (final row in rows)
          if ((row['sync_uuid'] as String?)?.isNotEmpty == true)
            row['sync_uuid'] as String,
      };
    } finally {
      stmt.dispose();
    }
  }

  /// Clears all water logs for a specific date (soft-deletes with tombstones by default).
  void clearDayWater(DateTime date, {String? userId, bool hardDelete = false}) {
    final uid = userId ?? effectiveUserId;
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    if (hardDelete) {
      final stmt = _db.prepare('''
        DELETE FROM water_logs WHERE user_id = ? AND date = ?;
      ''');
      try {
        stmt.execute([uid, dateStr]);
      } finally {
        stmt.dispose();
      }
      return;
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final stmt = _db.prepare('''
      UPDATE water_logs
      SET deleted_at = ?, updated_at = ?
      WHERE user_id = ? AND date = ? AND deleted_at IS NULL;
    ''');
    try {
      stmt.execute([nowIso, nowIso, uid, dateStr]);
    } finally {
      stmt.dispose();
    }
  }
}
