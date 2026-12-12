import 'package:sqlite3/common.dart';

/// Typed row projection for wildcard challenge overlap detection in Kalman sync.
class WildcardOverlapRow {
  const WildcardOverlapRow({
    required this.id,
    required this.status,
    required this.completedAt,
    required this.templateId,
    required this.targetMetric,
    required this.startDate,
    required this.endDate,
    required this.ruleKind,
    required this.rulePayload,
    required this.hitDates,
  });

  final String id;
  final String status;
  final String? completedAt;
  final String templateId;
  final String targetMetric;
  final String startDate;
  final String endDate;
  final String ruleKind;
  final String rulePayload;
  final Set<String> hitDates;
}

/// Focused SQL query helpers backing `ChallengesDao` and `AppDatabase` so
/// presentation-layer code never executes raw SQL against `db.rawDb`.
class ChallengesQueryHelpers {
  const ChallengesQueryHelpers._();

  static List<WildcardOverlapRow> loadWildcardOverlapRows(
    CommonDatabase db, {
    required String userId,
  }) {
    final hitDatesByChallenge = <String, Set<String>>{};
    final progressRows = db.select(
      '''
      SELECT cdp.challenge_id, cdp.date
      FROM challenge_daily_progress cdp
      INNER JOIN weekly_challenges wc ON wc.id = cdp.challenge_id
      WHERE wc.user_id = ?
        AND cdp.is_target_hit = 1
        AND (wc.is_wildcard = 1 OR wc.rule_kind = 'wildcard');
      ''',
      [userId],
    );
    for (final pRow in progressRows) {
      final cid = pRow['challenge_id'] as String? ?? '';
      final pDate = pRow['date'] as String? ?? '';
      if (cid.isNotEmpty && pDate.isNotEmpty) {
        hitDatesByChallenge.putIfAbsent(cid, () => <String>{}).add(pDate);
      }
    }

    final rows = db.select(
      '''
      SELECT id, status, completed_at, template_id, target_metric,
             week_start_date, week_end_date, rule_kind, rule_payload, is_wildcard
      FROM weekly_challenges
      WHERE user_id = ?
        AND status IN ('active', 'completed')
        AND (is_wildcard = 1 OR rule_kind = 'wildcard');
      ''',
      [userId],
    );

    final out = <WildcardOverlapRow>[];
    for (final row in rows) {
      final id = row['id'] as String? ?? '';
      final startDate = row['week_start_date'] as String? ?? '';
      final endDate = row['week_end_date'] as String? ?? '';
      if (startDate.isEmpty || endDate.isEmpty) continue;
      out.add(
        WildcardOverlapRow(
          id: id,
          status: (row['status'] as String? ?? '').toLowerCase(),
          completedAt: row['completed_at'] as String?,
          templateId: (row['template_id'] as String? ?? '').toLowerCase(),
          targetMetric: (row['target_metric'] as String? ?? '').toLowerCase(),
          startDate: startDate,
          endDate: endDate,
          ruleKind: (row['rule_kind'] as String? ?? '').toLowerCase(),
          rulePayload: (row['rule_payload'] as String? ?? '').toLowerCase(),
          hitDates: <String>{...?hitDatesByChallenge[id]},
        ),
      );
    }
    return out;
  }

  static Set<String> loadDismissedTemplateIdsForWeek(
    CommonDatabase db, {
    required String userId,
    required String weekStartIso,
  }) {
    final stmt = db.prepare('''
      SELECT template_id FROM weekly_challenges
      WHERE user_id = ? AND status = 'dismissed' AND week_start_date = ?
        AND template_id IS NOT NULL;
    ''');
    try {
      return stmt
          .select([userId, weekStartIso])
          .map((r) => r['template_id'] as String?)
          .whereType<String>()
          .toSet();
    } finally {
      stmt.dispose();
    }
  }

  static bool challengeIdExists(
    CommonDatabase db, {
    required String userId,
    required String challengeId,
  }) {
    return db.select(
      'SELECT 1 FROM weekly_challenges WHERE id = ? AND user_id = ? LIMIT 1;',
      [challengeId, userId],
    ).isNotEmpty;
  }
}
