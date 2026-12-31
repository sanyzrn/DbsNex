package com.sanyzrn.nex

import android.content.Context
import android.content.SharedPreferences
import android.util.AtomicFile
import android.text.format.DateFormat
import android.system.Os
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest

/** Recap-only override. Never changes the timeline/plan files or the app's AI cache. */
internal object NexRecapWidgetCache {
    // Match _BriefPreferences so cached text from older prompts is retired.
    private const val RECAP_REVISION = 2L

    private fun preferences(context: Context): SharedPreferences =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    private fun file(context: Context): AtomicFile =
        AtomicFile(File(context.noBackupFilesDir, "widget_recap_refresh.json"))

    private fun currentRecapAt(context: Context): Long =
        preferences(context).getLong("flutter.ai.daySummary.at", 0)

    // Restoring replaces the library file. Do not bring back a recap from
    // the discarded library even if the restored settings happen to match.
    private fun libraryIdentity(context: Context): String? = runCatching {
        val info = Os.stat(File(context.filesDir, "nex.sqlite").absolutePath)
        "${info.st_dev}:${info.st_ino}"
    }.getOrNull()

    fun canRefresh(context: Context): Boolean = runCatching {
        val prefs = preferences(context)
        !locked(prefs, System.currentTimeMillis()) &&
            prefs.getBoolean("flutter.home.day_summary", true) &&
            (prefs.getBoolean("flutter.ai.enabled", false) ||
                prefs.getString("flutter.brief.style", null) == "report") &&
            !prefs.getBoolean("flutter.restore.in_progress", false) &&
            NexWidgetSnapshot.read(context)?.appLock != true
    }.getOrDefault(false)

    /** Cold-start lock policy: never start a fresh read behind a closed lock. */
    private fun locked(prefs: SharedPreferences, now: Long): Boolean {
        if (!prefs.getBoolean("flutter.security.app_lock", false)) return false
        if (prefs.getBoolean("flutter.security.lock_closed", false)) return true
        return when (prefs.getString("flutter.security.lock_timing", null)) {
            "manual" -> false
            "after" -> {
                val left = prefs.getLong("flutter.security.lock_left_at", 0)
                val grace = prefs.getLong("flutter.security.lock_grace_seconds", 60)
                    .takeIf { it in 15L..3600L } ?: 60L
                left <= 0L || left > now || now - left >= grace * 1000L
            }
            else -> true
        }
    }

    fun settings(context: Context): String {
        val prefs = preferences(context)
        val relevant = prefs.all.toSortedMap().filterKeys {
            it in setOf("flutter.brief.style", "flutter.brief.length",
                    "flutter.brief.instruction", "flutter.brief.unlimited_tokens", "flutter.brief.useHabits",
                    "flutter.ai.enabled", "flutter.ai.outputLanguage",
                    "flutter.ai.provider", "flutter.ai.cloud_opt_in",
                    "flutter.home.day_summary", "flutter.appearance.locale",
                    "flutter.module.habits.on") ||
                it.startsWith("flutter.ai.baseUrl.") || it.startsWith("flutter.ai.model.")
        }
        val values = JSONArray().put(RECAP_REVISION)
        values.put(DateFormat.is24HourFormat(context))
        values.put(NexWidgetAppearance.localized(context).resources.configuration.locales[0].toLanguageTag())
        for ((key, value) in relevant) values.put(JSONArray().put(key).put(value.toString()))
        return MessageDigest.getInstance("SHA-256").digest(values.toString().toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
    }

    /** Caller passes the start time so an answer cannot replace a newer app recap. */
    @Synchronized fun write(context: Context, text: String, validUntil: Long, started: Long, settings: String): Boolean {
        if (!canRefresh(context) || text.length > 16_000 || validUntil <= System.currentTimeMillis() ||
            started <= currentRecapAt(context)) return false
        val library = libraryIdentity(context) ?: return false
        val file = file(context)
        return runCatching {
            val stream = file.startWrite()
            try {
                stream.write(JSONObject()
                    .put("started", started)
                    .put("settings", settings)
                    .put("library", library)
                    .put("validUntil", validUntil)
                    .put("text", text).toString().toByteArray(Charsets.UTF_8))
                file.finishWrite(stream)
                true
            } catch (error: Exception) {
                file.failWrite(stream)
                false
            }
        }.getOrDefault(false)
    }

    @Synchronized fun read(context: Context): NexWidgetSnapshot? {
        val base = NexWidgetSnapshot.read(context)?.let { snapshot ->
            val revision = preferences(context).getLong("flutter.ai.daySummary.revision", 0L)
            if (revision == RECAP_REVISION) snapshot else snapshot.copy(recap = "")
        }
        if (!canRefresh(context)) {
            // Drop old overrides on lock, AI/summary off, or a restore. In
            // particular, they must not reappear after toggling a setting back.
            file(context).delete()
            val prefs = preferences(context)
            if (base != null && !prefs.getBoolean("flutter.widget.show_when_locked", false) &&
                runCatching { locked(prefs, System.currentTimeMillis()) }.getOrDefault(true)) {
                return base.copy(appLock = true, notes = emptyList(), recap = "")
            }
            return base
        }
        val record = runCatching {
            JSONObject(String(file(context).readFully(), Charsets.UTF_8))
        }.getOrNull() ?: return base
        val started = record.optLong("started")
        val until = record.optLong("validUntil")
        if (started <= currentRecapAt(context) || until <= started ||
            record.optString("settings") != settings(context) ||
            record.optString("library") != libraryIdentity(context)) {
            file(context).delete()
            return base
        }
        return (base ?: NexWidgetSnapshot(false, started, emptyList(), "")).copy(
            recap = record.optString("text"),
            recapValidUntil = until,
        )
    }
}
