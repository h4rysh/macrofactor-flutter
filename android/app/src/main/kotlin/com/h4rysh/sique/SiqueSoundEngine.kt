package com.h4rysh.sique

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import java.util.concurrent.ConcurrentHashMap

/**
 * Native Android low-latency sound effects engine for Sique.
 *
 * Uses [SoundPool] with [AudioAttributes.USAGE_ASSISTANCE_SONIFICATION] so
 * sounds play with sub-10ms latency, 6-voice polyphony, and zero audio-focus
 * interruption (music and podcasts keep playing). Automatically respects
 * Android Silent and Vibrate ringer modes.
 */
object SiqueSoundEngine {
    private const val MAX_STREAMS = 6

    private val lock = Any()
    private var soundPool: SoundPool? = null
    private val soundIds = ConcurrentHashMap<String, Int>()
    private val loadedIds = ConcurrentHashMap.newKeySet<Int>()

    private val resourceMap: Map<String, Int> = mapOf(
        "detent" to R.raw.sique_detent,
        "tick" to R.raw.sique_tick,
        "nav" to R.raw.sique_nav,
        "sheet_open" to R.raw.sique_sheet_open,
        "sheet_close" to R.raw.sique_sheet_close,
        "log_food" to R.raw.sique_log_food,
        "water_drop" to R.raw.sique_water_drop,
        "barcode_lock" to R.raw.sique_barcode_lock,
        "weight_settle" to R.raw.sique_weight_settle,
        "theme_wipe" to R.raw.sique_theme_wipe,
        "delete_undo" to R.raw.sique_delete_undo,
        "error_knock" to R.raw.sique_error_knock,
        "milestone" to R.raw.sique_milestone,
    )

    fun preload(context: Context) {
        synchronized(lock) {
            if (soundPool != null) return
            try {
                val appContext = context.applicationContext
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val pool = SoundPool.Builder()
                    .setMaxStreams(MAX_STREAMS)
                    .setAudioAttributes(attrs)
                    .build()
                pool.setOnLoadCompleteListener { _, sampleId, status ->
                    if (status == 0) {
                        loadedIds.add(sampleId)
                    }
                }
                for ((name, resId) in resourceMap) {
                    val sampleId = pool.load(appContext, resId, 1)
                    if (sampleId != 0) {
                        soundIds[name] = sampleId
                    }
                }
                soundPool = pool
            } catch (_: Throwable) {
                soundPool = null
                soundIds.clear()
                loadedIds.clear()
            }
        }
    }

    fun play(
        context: Context,
        sound: String,
        volume: Float = 1.0f,
        rate: Float = 1.0f,
    ): Boolean {
        if (!isSystemSoundAllowed(context)) return false
        val pool = soundPool ?: run {
            preload(context)
            soundPool
        } ?: return false
        val sampleId = soundIds[sound] ?: return false
        if (!loadedIds.contains(sampleId)) return false
        return try {
            val safeVolume = volume.coerceIn(0f, 1f)
            val safeRate = rate.coerceIn(0.85f, 1.25f)
            pool.play(sampleId, safeVolume, safeVolume, 1, 0, safeRate) != 0
        } catch (_: Throwable) {
            false
        }
    }

    fun release() {
        synchronized(lock) {
            try {
                soundPool?.release()
            } catch (_: Throwable) {
                // Ignore release errors during teardown.
            } finally {
                soundPool = null
                soundIds.clear()
                loadedIds.clear()
            }
        }
    }

    private fun isSystemSoundAllowed(context: Context): Boolean {
        return try {
            val audioManager =
                context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    ?: return true
            audioManager.ringerMode == AudioManager.RINGER_MODE_NORMAL
        } catch (_: Throwable) {
            true
        }
    }
}
