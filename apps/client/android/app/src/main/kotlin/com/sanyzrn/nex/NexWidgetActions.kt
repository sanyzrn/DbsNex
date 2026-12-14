package com.sanyzrn.nex

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build

/**
 * Every way a tap on a widget reaches the app, and every way the app pushes
 * fresh views back out.
 *
 * Every one of these actions lands on [MainActivity] because that is where
 * the Dart bridge lives: the activity queues the request as a pending payload
 * and the running engine delivers it into the same path as the in-app
 * equivalent (FR-8.3 — OS surfaces are held to the same zero-decision rules).
 * Text capture and share-intent worked this way first; open-note and
 * refresh-recap joined them.
 */
object NexWidgetActions {

    /** Asks Dart to open the capture sheet on the timeline (FR-8.1). */
    const val ACTION_TEXT_CAPTURE = MainActivity.ACTION_TEXT_CAPTURE

    /** Asks Dart to open one note. Carries [EXTRA_NOTE_ID]. */
    //
    // Borrowed from [MainActivity] rather than spelled again, like the
    // capture action above it. These strings are matched against an incoming
    // intent by exact value: two copies of one of them is a pair that can
    // drift apart, and a row that silently opens nothing is what that would
    // look like.
    const val ACTION_OPEN_NOTE = MainActivity.ACTION_OPEN_NOTE

    const val EXTRA_NOTE_ID = MainActivity.EXTRA_NOTE_ID

    /**
     * Asks Dart for a fresh assistant brief — the Recap widget's refresh
     * button.
     *
     * It opens the app, and there is no version of it that does not. Writing
     * a brief means asking a model; a widget provider is a broadcast
     * receiver with about ten seconds to live and no Flutter engine behind
     * it, so nothing in this process can produce one. The button therefore
     * does the honest thing — it brings the timeline up, which re-asks the
     * way its own refresh button does and pushes the new snapshot back out.
     */
    const val ACTION_REFRESH_RECAP = MainActivity.ACTION_REFRESH_RECAP

    // Distinct request codes so the three PendingIntents can never collide:
    // PendingIntent matching is by request code and intent, and the open-note
    // template must stay separate from everything a plain tap can trigger.
    private const val RC_OPEN_APP = 0x4E650001
    private const val RC_TEXT_CAPTURE = 0x4E650002
    private const val RC_OPEN_NOTE = 0x4E650003
    private const val RC_REFRESH_RECAP = 0x4E650004
    private const val RC_OPEN_CYCLE = 0x4E650005
    private const val RC_OPEN_PLAN = 0x4E650006
    private const val RC_RECAP_ROW = 0x4E650007

    // One per capture-row button. The mode rides in an extra, and extras do
    // not take part in PendingIntent matching — five buttons sharing one
    // request code would all start whichever kind was registered last.
    private val RC_CAPTURE = mapOf(
        NexQuickCapture.MODE_TEXT to 0x4E650011,
        NexQuickCapture.MODE_VOICE to 0x4E650012,
        NexQuickCapture.MODE_PHOTO to 0x4E650013,
        NexQuickCapture.MODE_GALLERY to 0x4E650014,
        NexQuickCapture.MODE_CHECKLIST to 0x4E650015,
    )

    private val launchFlags =
        Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP

    /**
     * Asks for the timeline itself — a tap on a widget's header or
     * background.
     */
    const val ACTION_OPEN_TIMELINE = MainActivity.ACTION_OPEN_TIMELINE

    /**
     * Opens the timeline.
     *
     * It carries [ACTION_OPEN_TIMELINE] rather than nothing, and that is the
     * difference between "open Nex" and "open Nex where it was last left".
     * An actionless intent is what the launcher icon sends, and Android
     * answers it by resuming the task as it stood — so a tap on the brief
     * arrived in Settings for anyone whose last act in the app was opening
     * Settings. With an action, Dart hears about the tap and the timeline
     * comes forward.
     */
    fun openAppIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN_TIMELINE)
            .addFlags(launchFlags)

    /** Opens the timeline straight into text capture (FR-8.1 / ADR-027). */
    fun textCaptureIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION_TEXT_CAPTURE)
            .addFlags(launchFlags)

    /** Opens one note. The id arrives as a row's fill-in intent at tap time. */
    fun openNoteIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN_NOTE)
            .addFlags(launchFlags)

    fun openApp(context: Context): PendingIntent = activity(context, RC_OPEN_APP) {
        openAppIntent(context)
    }

    /** Opens «Cycle» — what a tap on either Cycle widget means. */
    fun openCycle(context: Context): PendingIntent = activity(context, RC_OPEN_CYCLE) {
        Intent(context, MainActivity::class.java)
            .setAction(MainActivity.ACTION_OPEN_CYCLE)
            .addFlags(launchFlags)
    }

    fun textCapture(context: Context): PendingIntent = activity(context, RC_TEXT_CAPTURE) {
        textCaptureIntent(context)
    }

    /**
     * Straight into one kind of capture — the Timeline widget's capture row.
     * The same action and extra as the quick-capture notification's buttons,
     * so Dart has one path for both.
     *
     * The request code falls back to the text-capture one rather than
     * throwing on a mode the map has never heard of: the map is a private
     * detail of this file, and a mode added to the row without a code added
     * here would otherwise crash the provider mid-broadcast — every widget
     * update, until someone found it. A fallback button that starts a text
     * note instead of the new kind is a bug to fix in daylight; a widget
     * that dies on redraw is an outage.
     */
    fun capture(context: Context, mode: String): PendingIntent =
        activity(context, RC_CAPTURE[mode] ?: RC_TEXT_CAPTURE) {
            textCaptureIntent(context).putExtra(NexQuickCapture.EXTRA_CAPTURE_MODE, mode)
        }

    /** Each row has its own immutable intent identity. Extras alone do not distinguish taps. */
    fun openPlan(context: Context, entryId: String? = null): PendingIntent =
        activity(context, RC_OPEN_PLAN) {
            Intent(context, MainActivity::class.java).setAction(MainActivity.ACTION_OPEN_PLAN)
                .addFlags(launchFlags).apply {
                    if (entryId != null) {
                        data = Uri.Builder().scheme("nex-widget").authority("plan")
                            .appendPath(entryId).build()
                        putExtra(MainActivity.EXTRA_PLAN_ENTRY_ID, entryId)
                    }
                }
        }

    fun openRecapRowTemplate(context: Context): PendingIntent =
        collectionTemplate(context, RC_RECAP_ROW, openAppIntent(context))

    /** Opens the timeline and asks it for a new brief (FR-8 / ADR-027). */
    fun refreshRecapIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION_REFRESH_RECAP)
            .addFlags(launchFlags)

    fun refreshRecap(context: Context): PendingIntent = activity(context, RC_REFRESH_RECAP) {
        refreshRecapIntent(context)
    }

    /**
     * The click template for the timeline list. It has to be created
     * [PendingIntent.FLAG_MUTABLE]: the fill-in intent that carries the note
     * id is merged in by the launcher at tap time, and an immutable
     * PendingIntent would silently swallow it — every row would open the app
     * with no note at all.
     */
    fun openNoteTemplate(context: Context): PendingIntent =
        collectionTemplate(context, RC_OPEN_NOTE, openNoteIntent(context))

    private fun collectionTemplate(context: Context, requestCode: Int, intent: Intent): PendingIntent {
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            flags = flags or PendingIntent.FLAG_MUTABLE
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    private inline fun activity(
        context: Context,
        requestCode: Int,
        intent: () -> Intent,
    ): PendingIntent = PendingIntent.getActivity(
        context,
        requestCode,
        intent(),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /**
     * Asks every widget provider to rebuild its views from the snapshot.
     *
     * An explicit broadcast carrying the widget ids routes through
     * [BroadcastReceiver] to `onUpdate` — the same path the system uses, so
     * there is exactly one rendering code path for "added", "restored" and
     * "the app changed something". `updatePeriodMillis` stays 0: freshness
     * is the app's job, and the app knows the moment its data moved.
     */
    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val providers = listOf(
            CaptureWidgetProvider::class.java,
            TimelineWidgetProvider::class.java,
            RecapWidgetProvider::class.java,
            PlanWidgetProvider::class.java,
            CycleWidgetProvider::class.java,
            CycleDiscreetWidgetProvider::class.java,
        )
        for (provider in providers) refresh(context, manager, provider)
    }

    fun refreshPlan(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        refresh(context, manager, PlanWidgetProvider::class.java)
    }

    private fun refresh(context: Context, manager: AppWidgetManager, provider: Class<*>) {
        val ids = manager.getAppWidgetIds(ComponentName(context, provider))
        if (ids.isEmpty()) return
        val update = Intent(context, provider).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        context.sendBroadcast(update)
    }
}
