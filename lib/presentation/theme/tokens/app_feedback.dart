import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_sounds.dart';

/// Atomic audio-haptic coordinator for Sique.
///
/// On Android, dispatches paired [SiqueHaptic] + [SiqueSound] intents in a
/// single `com.h4rysh.sique/feedback` MethodChannel call so vibration and sound
/// fire in lockstep (`< 2ms` skew) without dual-channel IPC jitter.
class AppFeedback {
  AppFeedback._();

  static const MethodChannel _channel = MethodChannel(
    'com.h4rysh.sique/feedback',
  );

  static bool get _inWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static bool get _useNativeAndroid => !kIsWeb && Platform.isAndroid;

  /// Plays a paired haptic + sound intent atomically on Android, respecting
  /// both [AppHaptics.enabled] and [AppSounds.enabled], the shared detent
  /// throttle, and the sound collision arbiter.
  static Future<void> playPair({
    SiqueHaptic haptic = SiqueHaptic.none,
    SiqueSound sound = SiqueSound.none,
    double volume = 1.0,
    double rate = 1.0,
    Duration minDetentInterval = AppMotion.detentThrottle,
  }) async {
    final String? hapticPattern;
    if (haptic == SiqueHaptic.none || !AppHaptics.enabled) {
      hapticPattern = null;
    } else if (haptic == SiqueHaptic.detent) {
      hapticPattern =
          AppHaptics.shouldAllowDetent(minInterval: minDetentInterval)
          ? AppHaptics.patternName(haptic)
          : null;
    } else {
      hapticPattern = AppHaptics.patternName(haptic);
    }

    final rawSoundName = AppSounds.soundName(sound);
    final String? soundKey;
    if (rawSoundName == null || !AppSounds.enabled) {
      soundKey = null;
    } else {
      soundKey =
          AppSounds.checkAndRecordArbiter(
            rawSoundName,
            minDetentInterval: minDetentInterval,
          )
          ? rawSoundName
          : null;
    }

    if (hapticPattern == null && soundKey == null) return;

    if (AppHaptics.hasTestHook || AppSounds.hasTestHook) {
      if (soundKey != null) {
        AppSounds.dispatchToTestHook(soundKey);
      }
      if (hapticPattern != null) {
        if (!AppHaptics.dispatchToTestHook(hapticPattern)) {
          await AppHaptics.runFallback(haptic);
        }
      }
      return;
    }

    if (!_useNativeAndroid || _inWidgetTest) {
      if (hapticPattern != null) {
        await AppHaptics.runFallback(haptic);
      }
      return;
    }

    try {
      final result = await _channel
          .invokeMapMethod<String, Object?>('playPair', {
            if (hapticPattern != null) 'haptic': hapticPattern,
            if (soundKey != null) 'sound': soundKey,
            'volume': volume.clamp(0.0, 1.0),
            'rate': rate.clamp(0.85, 1.25),
          });
      if (hapticPattern != null && result?['haptic'] != true) {
        await AppHaptics.runFallback(haptic);
      }
    } on MissingPluginException {
      if (hapticPattern != null) {
        await AppHaptics.runFallback(haptic);
      }
    } on PlatformException {
      if (hapticPattern != null) {
        await AppHaptics.runFallback(haptic);
      }
    } catch (_) {
      // Never disrupt UI interaction on unexpected feedback failures.
    }
  }
}
