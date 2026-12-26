import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';

/// Database singleton provider, overridden in main() or tests.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
    'databaseProvider must be overridden in ProviderScope',
  );
});

/// System clock provider, defaulting to real wall clock [DateTime.now].
/// Overridable in widget and golden tests to ensure deterministic time rendering.
final clockProvider = Provider<DateTime Function()>((ref) {
  return () => DateTime.now();
});

/// Riverpod 3 [Notifier] holding the currently selected date (`YYYY-MM-DD`).
class SelectedDateNotifier extends Notifier<String> {
  SelectedDateNotifier([this._initialDate]);

  final String? _initialDate;

  @override
  String build() {
    if (_initialDate != null) return _initialDate;
    final clock = ref.watch(clockProvider);
    return DateFormat('yyyy-MM-dd').format(clock());
  }

  void set(String dateStr) => state = dateStr;
}

/// Currently selected date in the dashboard and food log (YYYY-MM-DD).
final selectedDateProvider = NotifierProvider<SelectedDateNotifier, String>(
  SelectedDateNotifier.new,
);

/// Reusable Riverpod 3 [Notifier] for reactive integer revision counters.
class CounterRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;

  void set(int value) => state = value;
}

/// Root reactive user session epoch provider incremented whenever active user
/// logs out, deletes account, or switches sessions, forcing all user data
/// stores to rebuild.
final userDataEpochProvider = NotifierProvider<CounterRevisionNotifier, int>(
  CounterRevisionNotifier.new,
);

/// Global revision counter tracking food log additions, edits, and deletions.
final foodLogsRevisionProvider = NotifierProvider<CounterRevisionNotifier, int>(
  CounterRevisionNotifier.new,
);

/// Revision counter tracking food log settings changes.
final foodLogSettingsRevisionProvider =
    NotifierProvider<CounterRevisionNotifier, int>(CounterRevisionNotifier.new);

/// Revision counter tracking expenditure algorithm settings changes (e.g. sensitivity).
final expenditureSettingsRevisionProvider =
    NotifierProvider<CounterRevisionNotifier, int>(CounterRevisionNotifier.new);

/// Revision counter tracking daily biometrics (steps) sync/updates.
final biometricsRevisionProvider =
    NotifierProvider<CounterRevisionNotifier, int>(CounterRevisionNotifier.new);

/// Revision counter tracking challenge settings changes (e.g. retired templates, extreme wildcards).
final challengeSettingsRevisionProvider =
    NotifierProvider<CounterRevisionNotifier, int>(CounterRevisionNotifier.new);
