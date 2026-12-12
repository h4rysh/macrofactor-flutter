import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';

/// Database singleton provider, overridden in main() or tests.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
      'databaseProvider must be overridden in ProviderScope');
});

/// System clock provider, defaulting to real wall clock [DateTime.now].
/// Overridable in widget and golden tests to ensure deterministic time rendering.
final clockProvider = Provider<DateTime Function()>((ref) {
  return () => DateTime.now();
});

/// Currently selected date in the dashboard and food log (YYYY-MM-DD).
final selectedDateProvider = StateProvider<String>((ref) {
  final clock = ref.watch(clockProvider);
  return DateFormat('yyyy-MM-dd').format(clock());
});

/// Root reactive user session epoch provider incremented whenever active user
/// logs out, deletes account, or switches sessions, forcing all user data
/// stores to rebuild.
final userDataEpochProvider = StateProvider<int>((ref) => 0);

/// Global revision counter tracking food log additions, edits, and deletions.
final foodLogsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking food log settings changes.
final foodLogSettingsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking expenditure algorithm settings changes (e.g. sensitivity).
final expenditureSettingsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking daily biometrics (steps) sync/updates.
final biometricsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking challenge settings changes (e.g. retired templates, extreme wildcards).
final challengeSettingsRevisionProvider = StateProvider<int>((ref) => 0);
