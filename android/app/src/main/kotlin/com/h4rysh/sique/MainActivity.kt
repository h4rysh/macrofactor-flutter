package com.h4rysh.sique

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.h4rysh.sique/home_widget"
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateMacros") {
                val args = call.arguments as? Map<*, *>
                if (args == null) {
                    result.error("INVALID_ARGUMENTS", "Expected map arguments", null)
                    return@setMethodCallHandler
                }
                fun parseBoundedInt(key: String): Int? {
                    val v = args[key] as? Number ?: return null
                    val d = v.toDouble()
                    if (!d.isFinite()) return null
                    return d.toInt().coerceIn(-50000, 50000)
                }
                val kcal = parseBoundedInt("caloriesRemaining")
                val p = parseBoundedInt("proteinRemaining")
                val c = parseBoundedInt("carbsRemaining")
                val f = parseBoundedInt("fatRemaining")
                if (kcal == null || p == null || c == null || f == null) {
                    result.error("INVALID_ARGUMENTS", "Missing or non-finite macro values", null)
                    return@setMethodCallHandler
                }
                SiqueMacroWidgetProvider.saveAndRefresh(this, kcal, p, c, f)
                result.success(true)
            } else if (call.method == "clearMacros") {
                SiqueMacroWidgetProvider.clearAndRefresh(this)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.h4rysh.sique/haptics"
        ).setMethodCallHandler { call, result ->
            if (call.method == "play") {
                val args = call.arguments as? Map<*, *>
                val pattern = args?.get("pattern") as? String
                if (pattern.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENTS", "Expected non-empty pattern", null)
                    return@setMethodCallHandler
                }
                result.success(SiqueHapticEngine.play(this, pattern))
            } else {
                result.notImplemented()
            }
        }

        SiqueSoundEngine.acquire(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.h4rysh.sique/sounds"
        ).setMethodCallHandler { call, result ->
            if (call.method == "play") {
                val args = call.arguments as? Map<*, *>
                val sound = args?.get("sound") as? String
                if (sound.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENTS", "Expected non-empty sound", null)
                    return@setMethodCallHandler
                }
                val rawVol = (args["volume"] as? Number)?.toFloat() ?: 1.0f
                val rawRate = (args["rate"] as? Number)?.toFloat() ?: 1.0f
                val safeVol = if (rawVol.isFinite()) rawVol.coerceIn(0f, 1f) else 1.0f
                val safeRate = if (rawRate.isFinite()) rawRate.coerceIn(0.85f, 1.25f) else 1.0f
                result.success(SiqueSoundEngine.play(this, sound, safeVol, safeRate))
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.h4rysh.sique/feedback"
        ).setMethodCallHandler { call, result ->
            if (call.method == "playPair") {
                val args = call.arguments as? Map<*, *>
                val haptic = args?.get("haptic") as? String
                val sound = args?.get("sound") as? String
                val rawVol = (args?.get("volume") as? Number)?.toFloat() ?: 1.0f
                val rawRate = (args?.get("rate") as? Number)?.toFloat() ?: 1.0f
                val safeVol = if (rawVol.isFinite()) rawVol.coerceIn(0f, 1f) else 1.0f
                val safeRate = if (rawRate.isFinite()) rawRate.coerceIn(0.85f, 1.25f) else 1.0f
                val hapticPlayed = if (!haptic.isNullOrBlank()) {
                    SiqueHapticEngine.play(this, haptic)
                } else {
                    false
                }
                val soundPlayed = if (!sound.isNullOrBlank()) {
                    SiqueSoundEngine.play(this, sound, safeVol, safeRate)
                } else {
                    false
                }
                result.success(
                    mapOf(
                        "haptic" to hapticPlayed,
                        "sound" to soundPlayed,
                    )
                )
            } else {
                result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        SiqueSoundEngine.releaseRef()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onPause() {
        SiqueSoundEngine.pause()
        super.onPause()
    }

    override fun onResume() {
        SiqueSoundEngine.resume()
        SiqueHapticEngine.invalidatePolicyCache()
        super.onResume()
    }
}
