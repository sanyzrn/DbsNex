package com.sanyzrn.nex

import android.content.Context
import android.content.SharedPreferences
import android.text.format.DateFormat
import android.system.Os
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest

/** The same preference transaction feeds Home and every Recap widget. */
internal object NexRecapWidgetCache {
    // Match _BriefPreferences so cached text from older prompts is retired.
    private const val RECAP_REVISION = 2L

    private fun preferences(context: Context): SharedPreferences =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    private const val KEY = "flutter.ai.daySummary."
    fun restoring(context: Context) = preferences(context).getBoolean("flutter.restore.in_progress", false)

    fun currentRecapAt(context: Context): Long =
        preferences(context).getLong(KEY + "at", 0)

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
        val values = JSONArray().put(RECAP_REVISION).put(libraryIdentity(context))
        values.put(DateFormat.is24HourFormat(context))
        values.put(NexWidgetAppearance.localized(context).resources.configuration.locales[0].toLanguageTag())
        for ((key, value) in relevant) values.put(JSONArray().put(key).put(value.toString()))
        return MessageDigest.getInstance("SHA-256").digest(values.toString().toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
    }

    /** One edit publishes the text and all of its freshness/privacy metadata. */
    @Synchronized fun write(
        context: Context, text: String, validUntil: Long, started: Long,
        signature: String, date: String, source: String, habits: Boolean, local: Boolean,
    ): Boolean {
        val now = System.currentTimeMillis()
        if (!canRefresh(context) || settings(context) != signature || libraryIdentity(context) == null ||
            text.length > 16_000 || validUntil <= now || started <= currentRecapAt(context)) return false
        val prefs = preferences(context)
        if (local != (prefs.getString("flutter.brief.style", null) == "report")) return false
        if (habits && !habitsAllowed(prefs)) return false
        val edit = prefs.edit()
        if (local) {
            edit.putString(KEY + "report", JSONObject().put("text", text).put("until", validUntil)
                .put("habits", habits).toString())
        } else {
            edit.putString(KEY + "text", text)
                .putString(KEY + "date", date)
                .putString(KEY + "source", source)
                .putLong(KEY + "at", now)
                .putLong(KEY + "validUntil", validUntil)
                .putLong(KEY + "revision", RECAP_REVISION)
                .putBoolean(KEY + "habits", habits)
                .remove(KEY + "failedAt")
            if (!habits) edit.putString(KEY + "notesOnly", text)
            else if (prefs.getLong(KEY + "revision", 0) != RECAP_REVISION) edit.remove(KEY + "notesOnly")
        }
        edit.apply()
        return true
    }

    private fun habitsAllowed(prefs: SharedPreferences) =
        prefs.getBoolean("flutter.brief.useHabits", false) &&
            prefs.getBoolean("flutter.module.habits.on", false)

    @Synchronized fun read(context: Context): NexWidgetSnapshot? = runCatching {
        // Remove the obsolete override, including any old private content.
        File(context.noBackupFilesDir, "widget_recap_refresh.json").delete()
        val prefs = preferences(context)
        val now = System.currentTimeMillis()
        val base = NexWidgetSnapshot.read(context) ?: NexWidgetSnapshot(false, now, emptyList(), "")
        if (base.appLock || restoring(context) ||
            (!prefs.getBoolean("flutter.widget.show_when_locked", false) && locked(prefs, now))) {
            return base.copy(appLock = true, notes = emptyList(), recap = "")
        }
        val empty = base.copy(recap = "", recapValidUntil = 0)
        if (!prefs.getBoolean("flutter.home.day_summary", true)) return empty
        if (prefs.getString("flutter.brief.style", null) == "report") {
            val report = JSONObject(prefs.getString(KEY + "report", null) ?: return empty)
            if (report.optBoolean("habits", true) && !habitsAllowed(prefs)) return empty
            return base.copy(recap = report.optString("text"), recapValidUntil = report.optLong("until"))
        }
        if (!prefs.getBoolean("flutter.ai.enabled", false) ||
            prefs.getLong(KEY + "revision", 0) != RECAP_REVISION) return empty
        val notesOnly = prefs.getBoolean(KEY + "habits", false) && !habitsAllowed(prefs)
        val text = prefs.getString(KEY + if (notesOnly) "notesOnly" else "text", null).orEmpty()
        base.copy(recap = text, generatedAt = currentRecapAt(context),
            recapValidUntil = if (notesOnly) now else prefs.getLong(KEY + "validUntil", 0))
    }.getOrNull()
}
