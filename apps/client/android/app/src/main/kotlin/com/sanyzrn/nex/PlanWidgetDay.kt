package com.sanyzrn.nex

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Locale

/** Reads only the local day's projection; expired rows never spill into tomorrow. */
internal data class PlanWidgetDay(
    val now: Long,
    val nextUpdate: Long,
    val dates: Map<String, String> = emptyMap(),
    val rows: List<Entry> = emptyList(),
    val locked: Boolean = false,
) {
    data class Entry(val id: String, val at: Long, val label: Int, val title: String)

    companion object {
        private val labels = mapOf(
            "recurring" to R.string.widget_plan_recurring,
            "advance" to R.string.widget_plan_advance,
            "scheduledNote" to R.string.widget_plan_scheduled,
            "noteReminder" to R.string.widget_plan_reminder,
            "archiveReturn" to R.string.widget_plan_archive,
            "dailyNudge" to R.string.widget_plan_nudge,
        )

        fun read(context: Context, now: Long): PlanWidgetDay {
            val day = Calendar.getInstance().apply { timeInMillis = now }
            val key = String.format(Locale.ROOT, "%04d-%02d-%02d",
                day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH))
            val tomorrow = (day.clone() as Calendar).apply {
                add(Calendar.DATE, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            // The app-lock gate normally redacts the projection. Read its persisted
            // state too, so a clock update also honors a grace period when Flutter
            // was frozen or killed before its timer could fire.
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val lockAfter = lockAfter(prefs, now)
            val empty = PlanWidgetDay(now, minOf(tomorrow, lockAfter ?: tomorrow))
            if (lockAfter != null && lockAfter <= now) {
                return empty.copy(locked = true, nextUpdate = tomorrow)
            }
            val showTitles = prefs.getBoolean("flutter.widget.plan.show_titles", false)
            val snapshot = runCatching {
                JSONObject(File(context.filesDir, "nex_plan_widget.json").readText())
            }.getOrNull() ?: return empty
            if (snapshot.optInt("version") != 1) return empty
            if (snapshot.optBoolean("locked")) return empty.copy(locked = true)
            val data = snapshot.optJSONObject("days")?.optJSONObject(key) ?: return empty
            val midnight = day.apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            // A projection made in another time zone may resolve recurrences to
            // a different wall-clock time. Wait for Nex to rebuild it.
            if (midnight != data.optLong("start") || tomorrow != data.optLong("end")) return empty
            val array = data.optJSONArray("rows") ?: return empty
            val rows = buildList {
                for (index in 0 until array.length()) {
                    val row = array.optJSONObject(index) ?: continue
                    val at = row.optLong("at")
                    if (at < now || at >= tomorrow) continue
                    val id = row.optString("id").takeIf { it.isNotBlank() } ?: continue
                    val label = labels[row.optString("type")] ?: continue
                    add(Entry(id, at, label, if (showTitles) row.optString("title") else ""))
                    if (size == 3) break
                }
            }
            val next = rows.firstOrNull()?.let { minOf(empty.nextUpdate, it.at + 1) }
                ?: empty.nextUpdate
            return PlanWidgetDay(now, next,
                mapOf("en" to data.optString("en"), "fa" to data.optString("fa")), rows)
        }

        private fun lockAfter(prefs: SharedPreferences, now: Long): Long? {
            if (!prefs.getBoolean("flutter.security.app_lock", false) ||
                prefs.getBoolean("flutter.widget.show_when_locked", false)) return null
            if (prefs.getBoolean("flutter.security.lock_closed", false)) return now
            if (prefs.getString("flutter.security.lock_timing", null) != "after") return null
            val leftAt = prefs.getLong("flutter.security.lock_left_at", 0L)
            if (leftAt <= 0L || leftAt > now) return now
            val seconds = prefs.getLong("flutter.security.lock_grace_seconds", 60L)
                .takeIf { it in 15L..3600L } ?: 60L
            return leftAt + seconds * 1_000L
        }
    }
}
