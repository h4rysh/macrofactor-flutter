package com.h4rysh.sique

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import android.os.SystemClock
import android.view.accessibility.AccessibilityManager
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ThreadLocalRandom
import java.util.concurrent.atomic.AtomicInteger

/**
 * Native Android low-latency sound effects engine for Sique.
 *
 * - Immutable `@Volatile` [PoolState] prevents data races between `play()` and teardown.
 * - Reference-counted [acquire] / [releaseRef] prevents Activity recreation from
 *   destroying an active [SoundPool].
 * - Zero hard `SoundPool.stop()` calls so decaying tails never click or pop.
 * - Loads 3 round-robin takes for `detent` and `tick` plus subtle micro-variation
 *   (±2.5% rate, ±8% volume) to eliminate robotic repetition fatigue.
 * - Caches OS policy checks for 250ms: auto-mutes in Silent/Vibrate, DND,
 *   active calls, and TalkBack; ducks volume by 0.35x (-9 dB) when music is
 *   playing; suppresses rapid `detent` audio on high-latency Bluetooth A2DP.
 */
object SiqueSoundEngine {
    private const val MAX_STREAMS = 6
    private const val POLICY_CACHE_MS = 250L
    private const val MUSIC_DUCK_FACTOR = 0.50f
    private const val MEDIA_REF_FRACTION = 0.45f

    private class AudioPolicy(
        val allowed: Boolean,
        val musicActive: Boolean,
        val bluetoothA2dpActive: Boolean,
        val mediaFraction: Float,
    )

    private class PoolState(
        val pool: SoundPool,
        val soundIds: Map<String, Int>,
        val loadedIds: MutableSet<Int>,
    )

    private val lock = Any()
    private var refCount = 0

    @Volatile
    private var state: PoolState? = null

    @Volatile
    private var cachedPolicy = AudioPolicy(
        allowed = true,
        musicActive = false,
        bluetoothA2dpActive = false,
        mediaFraction = MEDIA_REF_FRACTION,
    )

    @Volatile
    private var lastPolicyCheckMs = -POLICY_CACHE_MS

    @Volatile
    private var audioManager: AudioManager? = null

    @Volatile
    private var notificationManager: NotificationManager? = null

    @Volatile
    private var accessibilityManager: AccessibilityManager? = null

    private val detentCounter = AtomicInteger(0)
    private val tickCounter = AtomicInteger(0)

    private val resourceMap: Map<String, Int> = mapOf(
        "detent" to R.raw.sique_detent,
        "detent_2" to R.raw.sique_detent_2,
        "detent_3" to R.raw.sique_detent_3,
        "tick" to R.raw.sique_tick,
        "tick_2" to R.raw.sique_tick_2,
        "tick_3" to R.raw.sique_tick_3,
        "nav" to R.raw.sique_nav,
        "sheet_open" to R.raw.sique_sheet_open,
        "sheet_close" to R.raw.sique_sheet_close,
        "log_food" to R.raw.sique_log_food,
        "barcode_lock" to R.raw.sique_barcode_lock,
        "weight_settle" to R.raw.sique_weight_settle,
        "theme_wipe" to R.raw.sique_theme_wipe,
        "delete_undo" to R.raw.sique_delete_undo,
        "error_knock" to R.raw.sique_error_knock,
        "milestone" to R.raw.sique_milestone,
    )

    private val roundRobinVariants: Map<String, List<String>> = mapOf(
        "detent" to listOf("detent", "detent_2", "detent_3"),
        "tick" to listOf("tick", "tick_2", "tick_3"),
    )

    private val tierGainMap: Map<String, Float> = mapOf(
        "detent" to 0.10f,
        "tick" to 0.14f,
        "nav" to 0.14f,
        "sheet_open" to 0.16f,
        "sheet_close" to 0.16f,
        "theme_wipe" to 0.20f,
        "delete_undo" to 0.24f,
        "error_knock" to 0.24f,
        "log_food" to 0.28f,
        "weight_settle" to 0.28f,
        "barcode_lock" to 0.28f,
        "milestone" to 0.35f,
    )

    private val priorityMap: Map<String, Int> = mapOf(
        "detent" to 1,
        "tick" to 1,
        "nav" to 1,
        "sheet_open" to 2,
        "sheet_close" to 2,
        "theme_wipe" to 2,
        "log_food" to 3,
        "weight_settle" to 3,
        "barcode_lock" to 3,
        "delete_undo" to 3,
        "error_knock" to 3,
        "milestone" to 4,
    )

    fun acquire(context: Context) {
        synchronized(lock) {
            refCount++
            cacheSystemServices(context.applicationContext)
            if (state != null) return
            createPoolLocked(context.applicationContext)
        }
    }

    fun releaseRef() {
        val toRelease: PoolState?
        synchronized(lock) {
            if (refCount > 0) refCount--
            if (refCount == 0 && state != null) {
                toRelease = state
                state = null
            } else {
                toRelease = null
            }
        }
        try {
            toRelease?.pool?.release()
        } catch (_: Throwable) {
            // Ignore release errors during teardown.
        }
    }

    fun pause() {
        try {
            state?.pool?.autoPause()
        } catch (_: Throwable) {
            // Ignore lifecycle pause errors.
        }
    }

    fun resume() {
        // Force fresh OS policy evaluation on foreground return.
        lastPolicyCheckMs = -POLICY_CACHE_MS
        try {
            state?.pool?.autoResume()
        } catch (_: Throwable) {
            // Ignore lifecycle resume errors.
        }
    }

    fun play(
        context: Context,
        sound: String,
        volume: Float = 1.0f,
        rate: Float = 1.0f,
    ): Boolean {
        val policy = getAudioPolicy(context)
        if (!policy.allowed) return false
        // Suppress rapid detent scrubbing ticks over high-latency Bluetooth A2DP
        // (haptics remain active for crisp tactile tracking).
        if (sound == "detent" && policy.bluetoothA2dpActive) return false

        val current = state ?: run {
            synchronized(lock) {
                cacheSystemServices(context.applicationContext)
                state ?: createPoolLocked(context.applicationContext)
            }
        } ?: return false

        val sampleId = resolveSampleId(current, sound) ?: return false
        if (!current.loadedIds.contains(sampleId)) return false

        return try {
            var finalVol = volume.coerceIn(0f, 1f)
            var finalRate = rate.coerceIn(0.85f, 1.25f)

            if (sound == "detent" || sound == "tick") {
                val rng = ThreadLocalRandom.current()
                val rateJitter = 0.975f + rng.nextFloat() * 0.05f
                val volJitter = 0.92f + rng.nextFloat() * 0.08f
                finalRate = (finalRate * rateJitter).coerceIn(0.85f, 1.25f)
                finalVol = (finalVol * volJitter).coerceIn(0f, 1f)
            }

            val tierGain = tierGainMap[sound] ?: 0.20f
            val mediaComp = if (policy.mediaFraction > MEDIA_REF_FRACTION) {
                MEDIA_REF_FRACTION / policy.mediaFraction
            } else {
                1.0f
            }
            val musicDuck = if (policy.musicActive) MUSIC_DUCK_FACTOR else 1.0f
            finalVol = (finalVol * tierGain * mediaComp * musicDuck).coerceIn(0f, 1f)

            val priority = priorityMap[sound] ?: 1
            val streamId = current.pool.play(
                sampleId,
                finalVol,
                finalVol,
                priority,
                0,
                finalRate,
            )
            streamId != 0
        } catch (_: Throwable) {
            false
        }
    }

    private fun resolveSampleId(current: PoolState, sound: String): Int? {
        val variants = roundRobinVariants[sound]
        if (variants != null && variants.isNotEmpty()) {
            val counter = if (sound == "detent") detentCounter else tickCounter
            val startIdx = (counter.getAndIncrement() and Int.MAX_VALUE) % variants.size
            for (offset in variants.indices) {
                val key = variants[(startIdx + offset) % variants.size]
                val candidate = current.soundIds[key]
                if (candidate != null && current.loadedIds.contains(candidate)) {
                    return candidate
                }
            }
        }
        return current.soundIds[sound]
    }

    private fun createPoolLocked(appContext: Context): PoolState? {
        return try {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val pool = SoundPool.Builder()
                .setMaxStreams(MAX_STREAMS)
                .setAudioAttributes(attrs)
                .build()
            val loaded = ConcurrentHashMap.newKeySet<Int>()
            pool.setOnLoadCompleteListener { _, sampleId, status ->
                if (status == 0) {
                    loaded.add(sampleId)
                }
            }
            val ids = HashMap<String, Int>(resourceMap.size)
            for ((name, resId) in resourceMap) {
                val sampleId = pool.load(appContext, resId, 1)
                if (sampleId != 0) {
                    ids[name] = sampleId
                }
            }
            PoolState(pool, ids, loaded).also { state = it }
        } catch (_: Throwable) {
            state = null
            null
        }
    }

    private fun cacheSystemServices(appContext: Context) {
        if (audioManager == null) {
            audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        }
        if (notificationManager == null) {
            notificationManager =
                appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        }
        if (accessibilityManager == null) {
            accessibilityManager =
                appContext.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
        }
    }

    private fun getAudioPolicy(context: Context): AudioPolicy {
        val now = SystemClock.elapsedRealtime()
        if (now - lastPolicyCheckMs < POLICY_CACHE_MS) {
            return cachedPolicy
        }
        val policy = evaluateAudioPolicy(context.applicationContext)
        cachedPolicy = policy
        lastPolicyCheckMs = now
        return policy
    }

    private fun evaluateAudioPolicy(appContext: Context): AudioPolicy {
        return try {
            cacheSystemServices(appContext)
            val am = audioManager
            var allowed = true
            var musicActive = false
            var bluetoothA2dp = false
            var mediaFraction = MEDIA_REF_FRACTION

            if (am != null) {
                if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL) {
                    allowed = false
                } else when (am.mode) {
                    AudioManager.MODE_IN_CALL,
                    AudioManager.MODE_IN_COMMUNICATION,
                    AudioManager.MODE_RINGTONE -> allowed = false
                }
                musicActive = am.isMusicActive
                val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                val curVol = am.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, maxVol)
                mediaFraction = curVol.toFloat() / maxVol.toFloat()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                    bluetoothA2dp = outputs.any { device ->
                        device.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                                device.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
                    }
                }
            }
            if (allowed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val nm = notificationManager
                if (nm != null) {
                    when (nm.currentInterruptionFilter) {
                        NotificationManager.INTERRUPTION_FILTER_PRIORITY,
                        NotificationManager.INTERRUPTION_FILTER_NONE,
                        NotificationManager.INTERRUPTION_FILTER_ALARMS -> allowed = false
                    }
                }
            }
            val a11y = accessibilityManager
            if (allowed && a11y != null && a11y.isTouchExplorationEnabled) {
                allowed = false
            }
            AudioPolicy(
                allowed = allowed,
                musicActive = musicActive,
                bluetoothA2dpActive = bluetoothA2dp,
                mediaFraction = mediaFraction,
            )
        } catch (_: Throwable) {
            AudioPolicy(
                allowed = true,
                musicActive = false,
                bluetoothA2dpActive = false,
                mediaFraction = MEDIA_REF_FRACTION,
            )
        }
    }
}
