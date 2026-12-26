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
class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier(this._db, [this._ref]) : super(_loadInitial(_db));

  final AppDatabase _db;
  final Ref? _ref;
  bool _isUpdatingProfile = false;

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
          _ref != null &&
          _hasProgramDrivingChanges(oldProfile, newProfile)) {
        final enteredReverse = oldProfile.reverseDietPacing == 'none' &&
            newProfile.reverseDietPacing != 'none';
        _ref.read(weeklyMacroProgramProvider.notifier).regenerateFromProfile(
              newProfile,
              applyReverseRamp: enteredReverse,
            );
      }
      _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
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

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return UserProfileNotifier(db, ref);
});

/// User unit-system preference ('imperial' -> lbs, default 'metric' -> kg).
class UseImperialUnitsNotifier extends StateNotifier<bool> {
  UseImperialUnitsNotifier(this._db, [this._ref])
      : super(_db.getSetting('unit_system', 'metric') == 'imperial');

  final AppDatabase _db;
  final Ref? _ref;

  void setImperial(bool useImperial) {
    _db.setSetting('unit_system', useImperial ? 'imperial' : 'metric');
    state = useImperial;
    _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final useImperialUnitsProvider =
    StateNotifierProvider<UseImperialUnitsNotifier, bool>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return UseImperialUnitsNotifier(db, ref);
});

/// User theme-mode preference ('system', 'light', 'dark').
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._db, [this._ref]) : super(_readInitial(_db));

  final AppDatabase _db;
  final Ref? _ref;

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
    _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return ThemeModeNotifier(db, ref);
});

/// Manages whether Sique's Precision Tactile Instrument sound effects are enabled.
class SoundEffectsNotifier extends StateNotifier<bool> {
  SoundEffectsNotifier(this._db, [this._ref]) : super(_load(_db)) {
    AppSounds.enabled = state;
  }

  final AppDatabase _db;
  final Ref? _ref;

  static bool _load(AppDatabase db) {
    return db.getSetting('sound_effects_enabled', 'true').toLowerCase() !=
        'false';
  }

  void setEnabled(bool enabled) {
    AppSounds.enabled = enabled;
    _db.setSetting('sound_effects_enabled', enabled.toString());
    state = enabled;
    _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final soundEffectsEnabledProvider =
    StateNotifierProvider<SoundEffectsNotifier, bool>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return SoundEffectsNotifier(db, ref);
});

class HapticsEnabledNotifier extends StateNotifier<bool> {
  HapticsEnabledNotifier(this._db, [this._ref]) : super(_load(_db)) {
    AppHaptics.enabled = state;
  }

  final AppDatabase _db;
  final Ref? _ref;

  static bool _load(AppDatabase db) {
    return db.getSetting('haptics_enabled', 'true').toLowerCase() != 'false';
  }

  void setEnabled(bool enabled) {
    AppHaptics.enabled = enabled;
    _db.setSetting('haptics_enabled', enabled.toString());
    state = enabled;
    _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

final hapticsEnabledProvider =
    StateNotifierProvider<HapticsEnabledNotifier, bool>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return HapticsEnabledNotifier(db, ref);
});
