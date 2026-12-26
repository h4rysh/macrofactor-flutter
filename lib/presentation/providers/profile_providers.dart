import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_sounds.dart';

/// Default user profile when app is first installed.
const defaultUserProfile = UserProfile(
  id: 'usr_me',
  name: 'Athlete',
  currentWeightKg: 75.0,
  targetWeightKg: 70.0,
  heightCm: 175.0,
  age: 28,
  isMale: true,
  goalType: GoalType.fatLoss,
  programMode: ProgramMode.coached,
  weeklyRateOfChangePct: -0.5,
  proteinPreference: ProteinPreference.high,
  calorieFloor: 1400.0,
  baselineExpenditureKcal: 2350.0,
);

/// User profile notifier managing goal configuration and persistence.
class UserProfileNotifier extends Notifier<UserProfile> {
  UserProfileNotifier([AppDatabase? db]) : _overrideDb = db;

  final AppDatabase? _overrideDb;
  late AppDatabase _db;
  bool _isUpdatingProfile = false;

  @override
  UserProfile build() {
    if (_overrideDb != null) {
      _db = _overrideDb;
    } else {
      ref.watch(userDataEpochProvider);
      _db = ref.watch(databaseProvider);
    }
    return _loadInitial(_db);
  }

  static UserProfile _loadInitial(AppDatabase db) {
    final existing = db.getUserProfile();
    if (existing != null) return existing;
    db.saveUserProfile(defaultUserProfile);
    return defaultUserProfile;
  }

  void updateProfile(UserProfile newProfile, {bool regenerateProgram = true}) {
    if (_isUpdatingProfile) return;
    _isUpdatingProfile = true;
    try {
      final oldProfile = state;
      _db.saveUserProfile(newProfile);
      state = newProfile;

      if (regenerateProgram &&
          _overrideDb == null &&
          _hasProgramDrivingChanges(oldProfile, newProfile)) {
        final enteredReverse =
            oldProfile.reverseDietPacing == 'none' &&
            newProfile.reverseDietPacing != 'none';
        ref
            .read(weeklyMacroProgramProvider.notifier)
            .regenerateFromProfile(
              newProfile,
              applyReverseRamp: enteredReverse,
            );
      }
      if (_overrideDb == null) {
        ref.read(cloudSyncStateProvider.notifier).syncRootState();
      }
    } finally {
      _isUpdatingProfile = false;
    }
  }

  static bool _hasProgramDrivingChanges(
    UserProfile oldProfile,
    UserProfile newProfile,
  ) {
    return oldProfile.goalType != newProfile.goalType ||
        oldProfile.currentWeightKg != newProfile.currentWeightKg ||
        oldProfile.targetWeightKg != newProfile.targetWeightKg ||
        oldProfile.heightCm != newProfile.heightCm ||
        oldProfile.age != newProfile.age ||
        oldProfile.isMale != newProfile.isMale ||
        oldProfile.baselineExpenditureKcal !=
            newProfile.baselineExpenditureKcal ||
        oldProfile.weeklyRateOfChangePct != newProfile.weeklyRateOfChangePct ||
        oldProfile.proteinPreference != newProfile.proteinPreference ||
        oldProfile.programMode != newProfile.programMode ||
        oldProfile.isInDietBreak != newProfile.isInDietBreak ||
        oldProfile.reverseDietPacing != newProfile.reverseDietPacing ||
        oldProfile.calorieFloor != newProfile.calorieFloor ||
        oldProfile.customCalories != newProfile.customCalories ||
        oldProfile.customProteinGrams != newProfile.customProteinGrams ||
        oldProfile.customCarbsGrams != newProfile.customCarbsGrams ||
        oldProfile.customFatGrams != newProfile.customFatGrams;
  }

  /// Syncs in-memory profile state after an atomic database transaction without
  /// triggering redundant persistence or regenerating the active macro program.
  void setProfileState(UserProfile profile) {
    state = profile;
  }
}

final userProfileProvider = NotifierProvider<UserProfileNotifier, UserProfile>(
  UserProfileNotifier.new,
);

/// User unit-system preference ('imperial' -> lbs, default 'metric' -> kg).
class UseImperialUnitsNotifier extends Notifier<bool> {
  late AppDatabase _db;

  @override
  bool build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    return _db.getSetting('unit_system', 'metric') == 'imperial';
  }

  void setImperial(bool useImperial) {
    _db.setSetting('unit_system', useImperial ? 'imperial' : 'metric');
    state = useImperial;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final useImperialUnitsProvider =
    NotifierProvider<UseImperialUnitsNotifier, bool>(
      UseImperialUnitsNotifier.new,
    );

/// User theme-mode preference ('system', 'light', 'dark').
class ThemeModeNotifier extends Notifier<ThemeMode> {
  late AppDatabase _db;

  @override
  ThemeMode build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    return _readInitial(_db);
  }

  static ThemeMode _readInitial(AppDatabase db) {
    final raw = db.getSetting('theme_mode', 'system');
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  void setThemeMode(ThemeMode mode) {
    _db.setSetting('theme_mode', mode.name);
    state = mode;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Manages whether Sique's Precision Tactile Instrument sound effects are enabled.
class SoundEffectsNotifier extends Notifier<bool> {
  late AppDatabase _db;

  @override
  bool build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    final enabled = _load(_db);
    AppSounds.enabled = enabled;
    return enabled;
  }

  static bool _load(AppDatabase db) {
    return db.getSetting('sound_effects_enabled', 'true').toLowerCase() !=
        'false';
  }

  void setEnabled(bool enabled) {
    AppSounds.enabled = enabled;
    _db.setSetting('sound_effects_enabled', enabled.toString());
    state = enabled;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final soundEffectsEnabledProvider =
    NotifierProvider<SoundEffectsNotifier, bool>(SoundEffectsNotifier.new);

class HapticsEnabledNotifier extends Notifier<bool> {
  late AppDatabase _db;

  @override
  bool build() {
    ref.watch(userDataEpochProvider);
    _db = ref.watch(databaseProvider);
    final enabled = _load(_db);
    AppHaptics.enabled = enabled;
    return enabled;
  }

  static bool _load(AppDatabase db) {
    return db.getSetting('haptics_enabled', 'true').toLowerCase() != 'false';
  }

  void setEnabled(bool enabled) {
    AppHaptics.enabled = enabled;
    _db.setSetting('haptics_enabled', enabled.toString());
    state = enabled;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final hapticsEnabledProvider = NotifierProvider<HapticsEnabledNotifier, bool>(
  HapticsEnabledNotifier.new,
);
