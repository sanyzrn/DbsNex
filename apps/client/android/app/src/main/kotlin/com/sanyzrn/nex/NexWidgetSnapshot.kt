package com.sanyzrn.nex

import android.content.Context
import android.text.format.DateFormat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Date

/**
 * The denormalized snapshot the Dart side writes for the home-screen widgets.
 *
 * The widget never reads the library database. SQLite belongs to Dart (it is
 * opened inside a worker isolate there), and a second reader — especially one
 * running in a different process boundary with its own lifecycle — would turn
 * every schema change into a cross-language contract. Instead the app writes
 * one small JSON file: everything the widgets may show, and nothing else.
 *
 * The file lives in the app's private storage (`filesDir` — the same directory
 * `getApplicationSupportDirectory()` hands Dart, where `nex.sqlite` itself
 * sits). The widget provider runs inside the same APK and UID, so it can read
 * it directly; no other app can see it, and there is no content provider to
 * misconfigure. See the widget README for the full data contract.
 *
 * Privacy is enforced at write time, not at read time: when the app lock is
 * enabled the snapshot carries an empty note list, so note content never
 * reaches a file the home screen renders from. The reader below trusts the
 * file the way the widget trusts the app — it is the app that wrote it.
 *
 * The JSON is parsed with `org.json`, which is part of the platform: a notes
 * app does not need a JSON library on board to read four fields.
 */
data class NexWidgetSnapshot(
    val appLock: Boolean,
    val generatedAt: Long,
    val notes: List<NexWidgetNote>,
    /** The assistant's brief, as lines. Empty when there is none. */
    val recap: String,
    /** When to label the recap as previous. Older snapshots can omit it. */
    val recapValidUntil: Long = 0L,
) {
    data class NexWidgetNote(
        val id: String,
        val type: String,
        val preview: String,
        val updatedAt: Long,
    )

    /** Older snapshots used the day of the file itself as the cutoff. */
    fun isRecapPrevious(nowMs: Long): Boolean {
        if (recapValidUntil > 0L) return nowMs >= recapValidUntil
        val written = Calendar.getInstance().apply { timeInMillis = generatedAt }
        val now = Calendar.getInstance().apply { timeInMillis = nowMs }
        return written.get(Calendar.YEAR) != now.get(Calendar.YEAR) ||
            written.get(Calendar.DAY_OF_YEAR) != now.get(Calendar.DAY_OF_YEAR)
    }

    companion object {
        /**
         * Bumped when the field set changes. The reader accepts this and
         * everything before it.
         *
         * Version 2 added [recap]. Reading version 1 has to keep working, and
         * the reason is a window of a few seconds rather than a hypothetical:
         * the file on disk during an upgrade is whatever the *old* app wrote,
         * and the launcher can draw a widget from it before the new app has
         * ever run. Refusing it would mean "Can't load widget" on every phone
         * that updated Nex, until the app was next opened.
         */
        const val SCHEMA_VERSION = 2

        /** The snapshot file, or null when there is nothing to show yet. */
        fun read(context: Context): NexWidgetSnapshot? {
            return try {
                val file = File(context.filesDir, FILE_NAME)
                if (!file.isFile) return null
                // One push asks every provider and both list factories to
                // look, and the answer cannot have changed between them. The
                // parse is what is worth skipping (providers run on the main
                // thread); the read is cheap, so the cache is keyed on the
                // text itself. A key of (modified time, length) would serve a
                // stale snapshot after a same-length edit inside the clock's
                // resolution, which is a second on some Android versions.
                val json = file.readText()
                // One field, so the text and what was parsed from it can
                // never be seen half-updated by two readers.
                val hit = cache
                if (hit != null && hit.first == json) {
                    hit.second
                } else {
                    parse(json).also { cache = json to it }
                }
            } catch (_: Exception) {
                // A snapshot the app half wrote, or one a newer schema produced:
                // the widget shows its empty state rather than a broken frame.
                null
            }
        }

        @Volatile private var cache: Pair<String, NexWidgetSnapshot?>? = null

        internal fun parse(json: String): NexWidgetSnapshot? {
            return try {
                val root = JSONObject(json)
                val version = root.optInt("version")
                // A newer file than this build understands is not readable;
                // an older one is, field by field, with the fields it does
                // not have taking their defaults.
                if (version < 1 || version > SCHEMA_VERSION) return null
                val appLock = root.optBoolean("appLock", false)
                val generatedAt = root.optLong("generatedAt", 0L)
                val rawNotes = root.optJSONArray("notes") ?: JSONArray()
                val notes = buildList {
                    for (i in 0 until rawNotes.length()) {
                        val note = rawNotes.optJSONObject(i) ?: continue
                        val id = note.optString("id")
                        if (id.isEmpty()) continue
                        add(
                            NexWidgetNote(
                                id = id,
                                type = note.optString("type", "text"),
                                preview = note.optString("preview"),
                                updatedAt = note.optLong("updatedAt", 0L),
                            )
                        )
                    }
                }
                // Never carried while the lock is closed, the same rule the
                // notes follow: a brief is made of what the notes say.
                val recap = if (appLock) "" else root.optString("recap", "")
                NexWidgetSnapshot(
                    appLock,
                    generatedAt,
                    notes,
                    recap,
                    root.optLong("recapValidUntil", 0L),
                )
            } catch (_: Exception) {
                null
            }
        }

        const val FILE_NAME = "nex_widget_snapshot.json"
    }
}

/** A timeline timestamp stays accurate even when the launcher keeps the same views. */
object NexWidgetTime {
    fun label(context: Context, epochMs: Long): String {
        val date = Date(epochMs)
        return listOf(
            DateFormat.getMediumDateFormat(context).format(date),
            DateFormat.getTimeFormat(context).format(date),
        ).joinToString(" · ")
    }
}
