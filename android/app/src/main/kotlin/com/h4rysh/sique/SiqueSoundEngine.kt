package com.h4rysh.sique

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import android.os.SystemClock
import android.view.accessibility.AccessibilityManager
import java.util.concurrent.ConcurrentHashMap

/**
 * Native Android low-latency sound effects engine for Sique.
 *
 * - Immutable `@Volatile` [PoolState] prevents data races between `play()` and teardown.
 * - Reference-counted [acquire] / [releaseRef] prevents Activity recreation from
 *   destroying an active [SoundPool].
 * - Uses [AudioAttributes.USAGE_MEDIA] + [AudioAttributes.CONTENT_TYPE_SONIFICATION]
 *   (no audio focus requested, so music/podcasts keep playing; hardware volume rocker
 *   controls Sique sounds directly).
 * - Caches OS policy checks for 250ms to eliminate binder IPC during 120Hz scrubbing,
 *   auto-muting in Silent/Vibrate, DND, active voice/VoIP calls, and TalkBack.
 * - Priority tiers + monophonic voice-stealing prevent detent/sheet comb filtering.
 */
object SiqueSoundEngine {
    private const val MAX_STREAMS = 6
    private const val POLICY_CACHE_MS = 250L

    private class PoolState(
        val pool: SoundPool,
        val soundIds: Map<String, Int>,
        val loadedIds: MutableSet<Int>,
        val activeStreams: ConcurrentHashMap<String, Int> = ConcurrentHashMap(),
    )

    private val lock = Any()
    private var refCount = 0
    @Volatile
    private var state: PoolState? = null

    @Volatile
    private var cachedAllowed = true
    @Volatile
    private var lastPolicyCheckMs = -POLICY_CACHE_MS

    @Volatile
    private var audioManager: AudioManager? = null
    @Volatile
    private var notificationManager: NotificationManager? = null
    @Volatile
    private var accessibilityManager: AccessibilityManager? = null

    private val resourceMap: Map<String, Int> = mapOf(
        "detent" to R.raw.sique_detent,
        "tick" to R.raw.sique_tick,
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
        if (!isSystemSoundAllowed(context)) return false
        val current = state ?: run {
            synchronized(lock) {
                cacheSystemServices(context.applicationContext)
                state ?: createPoolLocked(context.applicationContext)
            }
        } ?: return false

        val sampleId = current.soundIds[sound] ?: return false
        if (!current.loadedIds.contains(sampleId)) return false
        return try {
            // Monophonic voice-stealing for rapid detents and sheet open/close transitions.
            if (sound == "detent") {
                current.activeStreams["detent"]?.let { prev -> current.pool.stop(prev) }
            } else if (sound == "sheet_close") {
                current.activeStreams.remove("sheet_open")?.let { prev -> current.pool.stop(prev) }
            }

            val safeVolume = volume.coerceIn(0f, 1f)
            val safeRate = rate.coerceIn(0.85f, 1.25f)
            val priority = priorityMap[sound] ?: 1
            val streamId = current.pool.play(
                sampleId,
                safeVolume,
                safeVolume,
                priority,
                0,
                safeRate,
            )
            if (streamId != 0) {
                if (sound == "detent" || sound == "sheet_open") {
                    current.activeStreams[sound] = streamId
                }
                true
            } else {
                false
            }
        } catch (_: Throwable) {
            false
        }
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

    private fun isSystemSoundAllowed(context: Context): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (now - lastPolicyCheckMs < POLICY_CACHE_MS) {
            return cachedAllowed
        }
        val allowed = evaluateSystemSoundPolicy(context.applicationContext)
        cachedAllowed = allowed
        lastPolicyCheckMs = now
        return allowed
    }

    private fun evaluateSystemSoundPolicy(appContext: Context): Boolean {
        return try {
            cacheSystemServices(appContext)
            val am = audioManager
            if (am != null) {
                if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL) return false
                when (am.mode) {
                    AudioManager.MODE_IN_CALL,
                    AudioManager.MODE_IN_COMMUNICATION,
                    AudioManager.MODE_RINGTONE -> return false
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val nm = notificationManager
                if (nm != null) {
                    when (nm.currentInterruptionFilter) {
                        NotificationManager.INTERRUPTION_FILTER_PRIORITY,
                        NotificationManager.INTERRUPTION_FILTER_NONE,
                        NotificationManager.INTERRUPTION_FILTER_ALARMS -> return false
                    }
                }
            }
            val a11y = accessibilityManager
            if (a11y != null && a11y.isTouchExplorationEnabled) return false
            true
        } catch (_: Throwable) {
            true
        }
    }
}
