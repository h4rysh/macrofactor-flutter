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
 * - Caches `HAPTIC_FEEDBACK_ENABLED` for 250ms (invalidated in `MainActivity.onResume`).
 * - Falls back to [VibrationEffect.DEFAULT_AMPLITUDE] with ERM-perceptible durations
 *   on budget motors where `hasAmplitudeControl()` is false.
 */
object SiqueHapticEngine {
    private const val POLICY_CACHE_MS = 250L

    private class Capabilities(
        val hasVibrator: Boolean,
        val hasAmplitudeControl: Boolean,
        val lowTick: Boolean,
        val tick: Boolean,
        val click: Boolean,
        val thud: Boolean,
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
        val now = SystemClock.elapsedRealtime()
        if (now - lastPolicyCheckMs < POLICY_CACHE_MS) {
            return cachedEnabled
        }
        val enabled = try {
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
                    thud = hasVib && isS &&
                        v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_THUD),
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
                    thud = false,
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
            "selection", "detent" -> buildDetent(caps)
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
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_LOW_TICK, 0.45f)
                .compose()
        }
        if (caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.40f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return oneShot(caps, 8L, 50, 12L)
    }

    private fun buildLight(caps: Capabilities): VibrationEffect {
        if (caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.65f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return oneShot(caps, 12L, 80, 16L)
    }

    private fun buildMedium(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.75f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
        }
        return oneShot(caps, 18L, 125, 24L)
    }

    private fun buildHeavy(caps: Capabilities): VibrationEffect {
        if (caps.thud) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.85f)
                .compose()
        }
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return oneShot(caps, 28L, 200, 35L)
    }

    private fun buildThresholdSnap(caps: Capabilities): VibrationEffect {
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.88f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return oneShot(caps, 16L, 160, 22L)
    }

    private fun buildSuccess(caps: Capabilities): VibrationEffect {
        if (caps.tick && caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.55f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.85f, 60)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 16L, 60L, 24L),
            intArrayOf(0, 90, 0, 160),
        )
    }

    private fun buildMilestoneBloom(caps: Capabilities): VibrationEffect {
        if (caps.quickRise && caps.click && caps.tick) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE, 0.65f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.95f, 35)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.50f, 45)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 18L, 35L, 28L, 45L, 16L),
            intArrayOf(0, 100, 0, 190, 0, 110),
        )
    }

    private fun buildWarning(caps: Capabilities): VibrationEffect {
        if (caps.thud) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.80f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.60f, 55)
                .compose()
        }
        if (caps.click) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.90f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.65f, 55)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return waveform(
            caps,
            longArrayOf(0L, 24L, 55L, 20L),
            intArrayOf(0, 180, 0, 120),
        )
    }
}
