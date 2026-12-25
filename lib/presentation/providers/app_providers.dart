/// Lightweight, non-circular barrel exporting all feature provider modules.
///
/// Provider modules themselves must import `core_providers.dart` and specific
/// sibling modules directly rather than importing this barrel.
library;

export 'auth_providers.dart';
export 'cloud_sync_providers.dart';
export 'core_providers.dart';
export 'expenditure_providers.dart';
export 'food_log_providers.dart';
export 'health_sync_providers.dart';
export 'lifestyle_providers.dart';
export 'logging_streak_provider.dart';
export 'notification_providers.dart';
export 'profile_providers.dart';
export 'strategy_providers.dart';
export 'weight_providers.dart';
export 'workout_providers.dart';
