import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:sqlite3/common.dart';

/// Categories of dynamic behavioral challenges derived from habit deficits.
enum ChallengeType {
  proteinAnchor('Protein Anchor', 'Hit your personalized daily protein goal.'),
  proteinVolume(
      'Cumulative Protein', 'Hit your total weekly protein gram goal.'),
  fiberBuilder('Fiber & Satiety Builder', 'Reach at least 25g of fiber daily.'),
  produceBooster(
      'Produce Booster', 'Log 1+ serving of fresh fruits or vegetables.'),
  micronutrientFix(
      'Micronutrient Gap Fix', 'Close your most under-consumed nutrient gap.'),
  scaleCadence(
      'Consistent Weigh-In', 'Log your weight in the morning 5+ days.'),
  trainingConsistency(
      'Training Consistency', 'Complete your planned workouts this week.'),
  nightCapTamer(
      'Mindful Evening', 'Keep the kitchen closed after 9 PM on most nights.'),
  recompMeasure(
      'Waist Check-In', 'Log a 30-second waist measurement this week.');

  const ChallengeType(this.defaultTitle, this.defaultDescription);
  final String defaultTitle;
  final String defaultDescription;

  /// Decodes persisted [ChallengeType] names safely, mapping removed legacy
  /// types (such as `'hydrationHero'`) to a valid non-hydration fallback.
  static ChallengeType fromString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return ChallengeType.proteinAnchor;
    }
    final normalized = raw.trim().toLowerCase();
    for (final value in ChallengeType.values) {
      if (value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return ChallengeType.proteinAnchor;
  }
}

/// Lifecycle status for a weekly challenge.
enum ChallengeStatus {
  active,
  completed,
  dismissed,
  failed;

  static ChallengeStatus fromString(String val) {
    return ChallengeStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == val.toLowerCase(),
      orElse: () => ChallengeStatus.active,
    );
  }
}

/// A dynamic behavioral habit challenge for a 7-day coaching block.
@immutable
class WeeklyChallengeModel {
  const WeeklyChallengeModel({
    required this.id,
    this.userId = 'default_user',
    required this.type,
    required this.title,
    required this.description,
    required this.targetMetric,
    required this.targetValue,
    this.currentValue = 0.0,
    required this.unit,
    this.status = ChallengeStatus.active,
    required this.weekStartDate,
    required this.weekEndDate,
    this.completedAt,
    required this.createdAt,
    this.templateId,
    this.ruleKind,
    this.rulePayload,
    this.hintFoodIds,
    this.isWildcard = false,
  });

  final String id;
  final String userId;
  final ChallengeType type;
  final String title;
  final String description;
  final String targetMetric;
  final double targetValue;
  final double currentValue;
  final String unit;
  final ChallengeStatus status;
  final DateTime weekStartDate;
  final DateTime weekEndDate;
  final DateTime? completedAt;
  final DateTime createdAt;
  final String? templateId;
  final String? ruleKind;
  final String? rulePayload;
  final List<int>? hintFoodIds;
  final bool isWildcard;

  /// Parses `hint_food_ids` from either a JSON list, JSON-encoded array string, or CSV string.
  static List<int>? parseHintFoodIds(Object? raw) {
    if (raw == null) return null;
    if (raw is List) {
      return raw.whereType<num>().map((e) => e.toInt()).toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            return decoded.whereType<num>().map((e) => e.toInt()).toList();
          }
        } catch (e, st) {
          developer.log(
            'Failed to parse hint_food_ids JSON; falling back to CSV split',
            name: 'WeeklyChallengeModel',
            error: e,
            stackTrace: st,
          );
        }
      }
      return trimmed
          .split(',')
          .map((s) => int.tryParse(s.trim()))
          .whereType<int>()
          .toList();
    }
    return null;
  }

  /// Serializes [hintFoodIds] for SQLite `TEXT` storage (`null` when absent).
  static String? serializeHintFoodIdsForDb(List<int>? hintFoodIds) {
    if (hintFoodIds == null) return null;
    return jsonEncode(hintFoodIds);
  }

  /// Progress fraction in [0.0, 1.0].
  double get progressFraction {
    if (!targetValue.isFinite || !currentValue.isFinite) return 0.0;
    if (targetValue <= 0.0) return 1.0;
    return math.min(1.0, math.max(0.0, currentValue / targetValue));
  }

  /// Whether the target has been fulfilled.
  bool get isFulfilled => currentValue >= targetValue;

  /// Whether this challenge is still active.
  bool get isActive => status == ChallengeStatus.active;

  WeeklyChallengeModel copyWith({
    String? id,
    String? userId,
    ChallengeType? type,
    String? title,
    String? description,
    String? targetMetric,
    double? targetValue,
    double? currentValue,
    String? unit,
    ChallengeStatus? status,
    DateTime? weekStartDate,
    DateTime? weekEndDate,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
    String? templateId,
    String? ruleKind,
    String? rulePayload,
    List<int>? hintFoodIds,
    bool? isWildcard,
  }) {
    return WeeklyChallengeModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      title: title ?? this.title,
      description: description ?? this.description,
      targetMetric: targetMetric ?? this.targetMetric,
      targetValue: targetValue ?? this.targetValue,
      currentValue: currentValue ?? this.currentValue,
      unit: unit ?? this.unit,
      status: status ?? this.status,
      weekStartDate: weekStartDate ?? this.weekStartDate,
      weekEndDate: weekEndDate ?? this.weekEndDate,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
      templateId: templateId ?? this.templateId,
      ruleKind: ruleKind ?? this.ruleKind,
      rulePayload: rulePayload ?? this.rulePayload,
      hintFoodIds: hintFoodIds ?? this.hintFoodIds,
      isWildcard: isWildcard ?? this.isWildcard,
    );
  }

  factory WeeklyChallengeModel.fromRow(Row row) {
    return WeeklyChallengeModel(
      id: row['id'] as String,
      userId: row['user_id'] as String? ?? 'default_user',
      type: ChallengeType.fromString(row['type'] as String?),
      title: row['title'] as String,
      description: row['description'] as String,
      targetMetric: row['target_metric'] as String,
      targetValue: (row['target_value'] as num).toDouble(),
      currentValue: (row['current_value'] as num?)?.toDouble() ?? 0.0,
      unit: row['unit'] as String,
      status: ChallengeStatus.fromString(row['status']?.toString() ?? ''),
      weekStartDate:
          DateTime.tryParse(row['week_start_date']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
      weekEndDate: DateTime.tryParse(row['week_end_date']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      completedAt: row['completed_at'] != null
          ? DateTime.tryParse(row['completed_at'].toString())
          : null,
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      templateId: row['template_id'] as String?,
      ruleKind: row['rule_kind'] as String? ?? 'habit',
      rulePayload: row['rule_payload'] as String?,
      hintFoodIds: parseHintFoodIds(row['hint_food_ids']),
      isWildcard: (row['is_wildcard'] as int? ?? 0) == 1,
    );
  }

  /// Decodes a challenge map from JSON backups or rollback snapshots,
  /// mapping removed legacy types safely without throwing.
  factory WeeklyChallengeModel.fromMap(Map<String, dynamic> map) {
    return WeeklyChallengeModel(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'default_user',
      type: ChallengeType.fromString(map['type'] as String?),
      title: map['title'] as String,
      description: map['description'] as String,
      targetMetric: map['target_metric'] as String,
      targetValue: (map['target_value'] as num).toDouble(),
      currentValue: (map['current_value'] as num?)?.toDouble() ?? 0.0,
      unit: map['unit'] as String,
      status: ChallengeStatus.fromString(map['status'] as String),
      weekStartDate:
          DateTime.tryParse(map['week_start_date']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
      weekEndDate: DateTime.tryParse(map['week_end_date']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'].toString())
          : null,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      templateId: map['template_id'] as String?,
      ruleKind: map['rule_kind'] as String? ?? 'habit',
      rulePayload: map['rule_payload'] as String?,
      hintFoodIds: parseHintFoodIds(map['hint_food_ids']),
      isWildcard: map['is_wildcard'] is bool
          ? map['is_wildcard'] as bool
          : ((map['is_wildcard'] as num?)?.toInt() == 1),
    );
  }

  static String _formatLocalDate(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    return DateFormat('yyyy-MM-dd').format(local);
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'type': type.name,
        'title': title,
        'description': description,
        'target_metric': targetMetric,
        'target_value': targetValue,
        'current_value': currentValue,
        'unit': unit,
        'status': status.name,
        'week_start_date': _formatLocalDate(weekStartDate),
        'week_end_date': _formatLocalDate(weekEndDate),
        'completed_at': completedAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
        'template_id': templateId,
        'rule_kind': ruleKind ?? 'habit',
        'rule_payload': rulePayload,
        'hint_food_ids': hintFoodIds,
        'is_wildcard': isWildcard,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WeeklyChallengeModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          type == other.type &&
          currentValue == other.currentValue &&
          status == other.status &&
          templateId == other.templateId &&
          ruleKind == other.ruleKind &&
          rulePayload == other.rulePayload &&
          listEquals(hintFoodIds, other.hintFoodIds) &&
          isWildcard == other.isWildcard;

  @override
  int get hashCode => Object.hash(
        id,
        userId,
        type,
        currentValue,
        status,
        templateId,
        ruleKind,
        rulePayload,
        hintFoodIds == null ? null : Object.hashAll(hintFoodIds!),
        isWildcard,
      );
}

/// Daily breakdown tracking whether a specific challenge criteria was hit on a given date.
@immutable
class ChallengeDailyProgress {
  const ChallengeDailyProgress({
    required this.id,
    required this.challengeId,
    required this.date,
    required this.achievedValue,
    required this.isTargetHit,
  });

  final String id;
  final String challengeId;
  final String date;
  final double achievedValue;
  final bool isTargetHit;

  factory ChallengeDailyProgress.fromRow(Row row) {
    return ChallengeDailyProgress(
      id: row['id'] as String,
      challengeId: row['challenge_id'] as String,
      date: row['date'] as String,
      achievedValue: (row['achieved_value'] as num).toDouble(),
      isTargetHit: (row['is_target_hit'] as int) == 1,
    );
  }
}
