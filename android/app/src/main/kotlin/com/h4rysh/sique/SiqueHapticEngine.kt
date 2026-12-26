package com.h4rysh.sique

import android.content.Context
import android.os.Build
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

/**
 * Native Android haptic primitive engine for Sique.
 *
 * - Caches [Vibrator] and hardware primitive capabilities once on first use so
 *   120Hz scrubbing performs zero capability binder IPCs per tick.
 * - On Android 13+ (API 33+), lets [VibrationAttributes.USAGE_TOUCH] govern
 *   OS touch-feedback policy natively instead of the deprecated
 *   `Settings.System.HAPTIC_FEEDBACK_ENABLED` setting (which returns 0 on
 *   several OEM builds even while vibration is enabled).
 * - Uses Android HAL-calibrated primitive intensities (0.55–1.0) and avoids
 *   weak `PRIMITIVE_THUD` for `heavy`/`warning`.
 * - Falls back to [VibrationEffect.DEFAULT_AMPLITUDE] with ERM-perceptible
 *   durations on budget motors where `hasAmplitudeControl()` is false.
 */
object SiqueHapticEngine {
    private const val POLICY_CACHE_MS = 250L

    private class Capabilities(
        val hasVibrator: Boolean,
        val hasAmplitudeControl: Boolean,
        val lowTick: Boolean,
        val tick: Boolean,
        val click: Boolean,
        val quickRise: Boolean,
    )

    private val lock = Any()

    @Volatile
    private var cachedVibrator: Vibrator? = null

    @Volatile
    private var cachedCaps: Capabilities? = null

    @Volatile
    private var cachedEnabled: Boolean = true

    @Volatile
    private var lastPolicyCheckMs: Long = -POLICY_CACHE_MS

    fun invalidatePolicyCache() {
        lastPolicyCheckMs = -POLICY_CACHE_MS
    }

    fun play(context: Context, pattern: String): Boolean {
        val appContext = context.applicationContext
        if (!isSystemHapticsEnabled(appContext)) return false
        val (vibrator, caps) = resolveVibratorAndCaps(appContext) ?: return false
        if (!caps.hasVibrator) return false
        return try {
            val effect = buildEffect(caps, pattern) ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val attrs = VibrationAttributes.Builder()
                    .setUsage(VibrationAttributes.USAGE_TOUCH)
                    .build()
                vibrator.vibrate(effect, attrs)
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(effect)
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isSystemHapticsEnabled(appContext: Context): Boolean {
        // On Android 13+, VibrationAttributes.USAGE_TOUCH enforces per-category
        // touch-feedback settings natively; Settings.System.HAPTIC_FEEDBACK_ENABLED
        // is deprecated and can return 0 on Samsung/Xiaomi/Nothing builds.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return true
        }
        val now = SystemClock.elapsedRealtime()
        if (now - lastPolicyCheckMs < POLICY_CACHE_MS) {
            return cachedEnabled
        }
        val enabled = try {
            @Suppress("DEPRECATION")
            Settings.System.getInt(
                appContext.contentResolver,
                Settings.System.HAPTIC_FEEDBACK_ENABLED,
                1
            ) != 0
        } catch (_: Throwable) {
            true
        }
        cachedEnabled = enabled
        lastPolicyCheckMs = now
        return enabled
    }

    private fun resolveVibratorAndCaps(appContext: Context): Pair<Vibrator, Capabilities>? {
        val existingV = cachedVibrator
        val existingC = cachedCaps
        if (existingV != null && existingC != null) {
            return existingV to existingC
        }
        return synchronized(lock) {
            val v = cachedVibrator ?: try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val manager =
                        appContext.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                    manager?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                }
            } catch (_: Throwable) {
                null
            } ?: return@synchronized null

            cachedVibrator = v
            val c = cachedCaps ?: try {
                val hasVib = v.hasVibrator()
                val hasAmp = v.hasAmplitudeControl()
                val isR = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                val isS = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
                Capabilities(
                    hasVibrator = hasVib,
                    hasAmplitudeControl = hasAmp,
                    lowTick = hasVib && isS &&
                        v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_LOW_TICK),
                    tick = hasVib && isR &&
                        v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_TICK),
                    click = hasVib && isR &&
                        v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_CLICK),
                    quickRise = hasVib && isR &&
                        v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE),
                )
            } catch (_: Throwable) {
                Capabilities(
                    hasVibrator = true,
                    hasAmplitudeControl = false,
                    lowTick = false,
                    tick = false,
                    click = false,
                    quickRise = false,
                )
            }
            cachedCaps = c
            v to c
        }
    }

    private fun oneShot(caps: Capabilities, durationMs: Long, amp: Int, ermDurationMs: Long): VibrationEffect {
        return if (caps.hasAmplitudeControl) {
            VibrationEffect.createOneShot(durationMs, amp)
        } else {
            VibrationEffect.createOneShot(ermDurationMs, VibrationEffect.DEFAULT_AMPLITUDE)
        }
    }

    private fun waveform(caps: Capabilities, timings: LongArray, amps: IntArray): VibrationEffect {
        return if (caps.hasAmplitudeControl) {
            VibrationEffect.createWaveform(timings, amps, -1)
        } else {
            VibrationEffect.createWaveform(timings, -1)
        }
    }

    private fun buildEffect(caps: Capabilities, pattern: String): VibrationEffect? {
        return when (pattern) {
            "detent" -> buildDetent(caps)
            "selection" -> buildSelection(caps)
            "light" -> buildLight(caps)
            "medium" -> buildMedium(caps)
            "heavy" -> buildHeavy(caps)
            "thresholdSnap" -> buildThresholdSnap(caps)
            "success" -> buildSuccess(caps)
            "milestoneBloom" -> buildMilestoneBloom(caps)
            "warning" -> buildWarning(caps)
            else -> null
        }
    }

    private fun buildDetent(caps: Capabilities): VibrationEffect {
        if (caps.lowTick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_LOW_TICK, 0.75f)
                .compose()
        }
        if (caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.55f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return oneShot(caps, 10L, 75, 12L)
    }

    private fun buildSelection(caps: Capabilities): VibrationEffect {
        if (caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.75f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return oneShot(caps, 12L, 95, 14L)
    }

    private fun buildLight(caps: Capabilities): VibrationEffect {
        if (caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.90f)
                .compose()
        }
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.55f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return oneShot(caps, 14L, 115, 16L)
    }

    private fun buildMedium(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.85f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
        }
        return oneShot(caps, 20L, 165, 24L)
    }

    private fun buildHeavy(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return oneShot(caps, 28L, 230, 35L)
    }

    private fun buildThresholdSnap(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.95f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return oneShot(caps, 18L, 195, 22L)
    }

    private fun buildSuccess(caps: Capabilities): VibrationEffect {
        if (caps.tick && caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.70f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.92f, 60)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 16L, 60L, 24L),
            intArrayOf(0, 120, 0, 190),
        )
    }

    private fun buildMilestoneBloom(caps: Capabilities): VibrationEffect {
        if (caps.quickRise && caps.click && caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE, 0.75f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f, 65)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.70f, 70)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 20L, 65L, 30L, 70L, 18L),
            intArrayOf(0, 130, 0, 220, 0, 130),
        )
    }

    private fun buildWarning(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.75f, 65)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 26L, 65L, 22L),
            intArrayOf(0, 220, 0, 160),
        )
    }
}
