package com.h4rysh.sique

import android.content.Context
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

/**
 * Native Android haptic primitive engine for Sique.
 *
 * Uses Android 11+ (API 30/31+) [VibrationEffect.Composition] primitives for
 * crisp, mechanical tactile feedback while automatically falling back to
 * predefined effects or one-shot waveforms on older or limited hardware.
 * Always respects the device's system Touch Feedback setting.
 */
object SiqueHapticEngine {
    fun play(context: Context, pattern: String): Boolean {
        if (!isSystemHapticsEnabled(context)) return false
        val vibrator = resolveVibrator(context) ?: return false
        return try {
            if (!vibrator.hasVibrator()) return false
            val effect = buildEffect(vibrator, pattern) ?: return false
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

    private fun isSystemHapticsEnabled(context: Context): Boolean {
        return try {
            Settings.System.getInt(
                context.contentResolver,
                Settings.System.HAPTIC_FEEDBACK_ENABLED,
                1
            ) != 0
        } catch (_: Throwable) {
            true
        }
    }

    private fun resolveVibrator(context: Context): Vibrator? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager =
                    context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun buildEffect(vibrator: Vibrator, pattern: String): VibrationEffect? {
        return when (pattern) {
            "selection", "detent" -> buildDetent(vibrator)
            "light" -> buildLight(vibrator)
            "medium" -> buildMedium(vibrator)
            "heavy" -> buildHeavy(vibrator)
            "thresholdSnap" -> buildThresholdSnap(vibrator)
            "success" -> buildSuccess(vibrator)
            "milestoneBloom" -> buildMilestoneBloom(vibrator)
            "warning" -> buildWarning(vibrator)
            else -> null
        }
    }

    private fun supportsAll(vibrator: Vibrator, vararg primitives: Int): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            vibrator.areAllPrimitivesSupported(*primitives)
    }

    private fun buildDetent(vibrator: Vibrator): VibrationEffect {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            vibrator.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_LOW_TICK)
        ) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_LOW_TICK, 0.45f)
                .compose()
        }
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_TICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.40f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return VibrationEffect.createOneShot(8L, 50)
    }

    private fun buildLight(vibrator: Vibrator): VibrationEffect {
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_TICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.65f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        return VibrationEffect.createOneShot(12L, 80)
    }

    private fun buildMedium(vibrator: Vibrator): VibrationEffect {
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_CLICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.75f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
        }
        return VibrationEffect.createOneShot(18L, 125)
    }

    private fun buildHeavy(vibrator: Vibrator): VibrationEffect {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            vibrator.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_THUD)
        ) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.85f)
                .compose()
        }
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_CLICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return VibrationEffect.createOneShot(28L, 200)
    }

    private fun buildThresholdSnap(vibrator: Vibrator): VibrationEffect {
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_CLICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.88f)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        }
        return VibrationEffect.createOneShot(16L, 160)
    }

    private fun buildSuccess(vibrator: Vibrator): VibrationEffect {
        if (supportsAll(
                vibrator,
                VibrationEffect.Composition.PRIMITIVE_TICK,
                VibrationEffect.Composition.PRIMITIVE_CLICK
            )
        ) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.55f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.85f, 60)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return VibrationEffect.createWaveform(
            longArrayOf(0L, 12L, 60L, 20L),
            intArrayOf(0, 90, 0, 160),
            -1
        )
    }

    private fun buildMilestoneBloom(vibrator: Vibrator): VibrationEffect {
        if (supportsAll(
                vibrator,
                VibrationEffect.Composition.PRIMITIVE_QUICK_RISE,
                VibrationEffect.Composition.PRIMITIVE_CLICK,
                VibrationEffect.Composition.PRIMITIVE_TICK
            )
        ) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE, 0.65f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.95f, 35)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.50f, 45)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return VibrationEffect.createWaveform(
            longArrayOf(0L, 18L, 35L, 24L, 45L, 12L),
            intArrayOf(0, 100, 0, 190, 0, 110),
            -1
        )
    }

    private fun buildWarning(vibrator: Vibrator): VibrationEffect {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            vibrator.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_THUD)
        ) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.80f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.60f, 55)
                .compose()
        }
        if (supportsAll(vibrator, VibrationEffect.Composition.PRIMITIVE_CLICK)) {
            return VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.90f)
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.65f, 55)
                .compose()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
        }
        return VibrationEffect.createWaveform(
            longArrayOf(0L, 24L, 55L, 16L),
            intArrayOf(0, 180, 0, 120),
            -1
        )
    }
}
