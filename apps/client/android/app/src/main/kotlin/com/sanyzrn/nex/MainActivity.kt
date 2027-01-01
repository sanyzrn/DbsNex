package com.sanyzrn.nex

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import android.provider.Settings
import android.service.quicksettings.TileService
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.Toast
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.UUID
import org.json.JSONObject

open class MainActivity : FlutterFragmentActivity() {
    /**
     * Whether this window exists only to receive a share, and should take
     * itself down once one has been captured.
     *
     * False here: the launcher's own Activity is where the app lives, and a
     * share that lands on it (an in-app pick, a widget tap) leaves it open.
     * [ShareActivity] overrides it.
     */
    protected open val closesAfterShare = false

    private var channel: MethodChannel? = null
    private val pending = linkedMapOf<String, Map<String, String>>()
    private val deferred = mutableSetOf<String>()
    private val inbox by lazy { getSharedPreferences("capture_inbox", MODE_PRIVATE) }
    private var captureRequestId: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        captureRequestId = savedInstanceState?.getString("nex.captureRequestId")
        super.onCreate(savedInstanceState)
        // Cold start with a chosen Night: Android's dark qualifier cannot
        // tell the user's Night from Soft Dark, so the window the splash
        // hands over to opened on Soft Dark's grey before the app's own
        // first black frame — the flash docs/16-design-language.md
        // documents. The choice lives in plain SharedPreferences, written
        // long before this launch; painting the window black here covers
        // the gap between the splash and the first frame. The system
        // splash's own background still follows the qualifier — the
        // handoff is the part that is ours.
        if (isChosenNight()) window.setBackgroundDrawableResource(android.R.color.black)
        if (!closesAfterShare) NexDisplayRefreshRate.apply(this)
    }

    override fun onResume() {
        super.onResume()
        if (!closesAfterShare) NexDisplayRefreshRate.apply(this)
    }

    /** Night on its own, not Soft Dark following the system's dark mode. */
    private fun isChosenNight(): Boolean {
        val theme = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .getString("flutter.appearance.theme", null)
        // 'dark' is the legacy wire value for Night — NexAppearanceMode.fromWire.
        return theme == "night" || theme == "dark"
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // A private copy whose wipe could not run in the background (a killed
        // process, or Android 10+ hiding the clipboard) is erased now. Focus,
        // not resume: Android 10+ lets only the focused window read it.
        if (hasFocus) NexPrivateClipboard.sweep(this, foreground = true)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("nex.captureRequestId", captureRequestId)
        super.onSaveInstanceState(outState)
    }

    private fun nextCapture(): Map<String, String>? = synchronized(inboxClaimLock) {
        val candidates = pending.values.toList() + inbox.all.entries.mapNotNull {
            runCatching {
                val json = JSONObject(it.value as String)
                json.keys().asSequence().associateWith { key -> json.getString(key) }
            }.getOrNull()
        }
        val next = candidates.filter {
            val id = it["requestId"]
            id != null && id !in deferred && (claimed[id] == null || claimed[id] === this)
        }.minByOrNull { it["receivedAt"].orEmpty() }
        next?.get("requestId")?.let { claimed[it] = this }
        next
    }
    private var picker: MethodChannel.Result? = null
    private var pickingBackup = false

    /** Waiting on the folder picker for automatic backups (W1.6). */
    private var folderPicker: MethodChannel.Result? = null

    // "Save to device": the answer waiting on the system's save dialog, and
    // the file it will copy once a place is chosen.
    private var saver: MethodChannel.Result? = null
    private var pendingSave: File? = null

    /**
     * Where the two preview renderers run.
     *
     * A MethodChannel handler is invoked on the platform's main thread, and
     * both of these open a file, decode it, scale it and compress the result:
     * a 4K frame or a dense PDF page is tens of milliseconds at best and well
     * past the ANR threshold at worst, all of it on the thread that draws the
     * app. Dart already awaits the answer, so nothing about the call's shape
     * changes by moving the work off it.
     *
     * One thread, not a pool: each of these holds a full-size bitmap, and two
     * at once is two of them.
     */
    private val waveformExecutor = Executors.newSingleThreadExecutor()
    private val renderExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "nex-preview").apply { isDaemon = true }
    }

    /**
     * Where a shared or picked file is copied out of its content provider.
     *
     * Its own thread rather than [renderExecutor]'s, because the reason that
     * one is single-threaded is bitmap memory, and a file copy holds none. On
     * a shared executor a one-gigabyte video would sit in front of every
     * thumbnail the timeline wanted to draw while it copied.
     */
    private val ioExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "nex-io").apply { isDaemon = true }
    }

    private val mainHandler = Handler(Looper.getMainLooper())

    /**
     * Runs [work] off the main thread and answers [result] back on it.
     *
     * A `MethodChannel.Result` may only be used from the main thread, and a
     * failure inside [work] is an absence rather than an error: every caller
     * on the Dart side treats null as "no preview here" already.
     */
    private fun <T> replyAsync(
        result: MethodChannel.Result,
        executor: ExecutorService = renderExecutor,
        work: () -> T?,
    ) {
        executor.execute {
            val value = runCatching(work).getOrNull()
            mainHandler.post {
                // The engine can be gone by now — the sheet that asked was
                // closed, or the Activity was recreated. Answering a result
                // nobody is listening to throws rather than being ignored.
                runCatching { result.success(value) }
            }
        }
    }

    private var landscapeTilt: NexLandscapeTilt? = null
    private var displayDiagnostics: NexDisplayDiagnostics? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        NexRecapSync.attach(this, engine)
        landscapeTilt = NexLandscapeTilt(this, engine.dartExecutor.binaryMessenger)
        displayDiagnostics = NexDisplayDiagnostics(
            this,
            engine.dartExecutor.binaryMessenger,
            getRenderMode().name.lowercase(),
        )
        MethodChannel(engine.dartExecutor.binaryMessenger, "nex/daily_nudge")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        // The answer is whether the OS took the alarm, not
                        // whether the JSON was stored: the settings screen
                        // reports "not scheduled" on false instead of
                        // promising a notification the phone will never post.
                        "configure" -> result.success(
                            NexDailyNudgeReceiver.configure(applicationContext, call.arguments as String))
                        "cancel" -> {
                            NexDailyNudgeReceiver.cancel(applicationContext)
                            result.success(null)
                        }
                        // Failures that happened while the app was not running
                        // — a boot whose alarm was refused, a post the shade
                        // dropped — for the shared diagnostics file.
                        "status" -> result.success(
                            NexDailyNudgeReceiver.lastError(applicationContext))
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("DAILY_NUDGE", error.message, null)
                }
            }
        NexEmbedder.register(engine.dartExecutor.binaryMessenger, applicationContext)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "nex/os_capture")
        channel?.setMethodCallHandler { call, result -> when (call.method) {
            "applicationId" -> result.success(packageName)
            "hideKeyboard" -> {
                // The editor's own hasFocus() does not tell us whether this
                // window has an IME to dismiss. Use the activity token, before
                // the editor's route is removed.
                val token = window.decorView.applicationWindowToken
                currentFocus?.clearFocus()
                (getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager)
                    ?.hideSoftInputFromWindow(token, 0)
                result.success(null)
            }
            "audioWaveform" -> {
                val path = call.argument<String>("path")
                if (path == null) result.error("path", "Missing audio path", null)
                else replyAsync(result, waveformExecutor) {
                    val file = requireNotNull(inAppStorage(path))
                    NexAudioWaveform.read(file.path)
                }
            }
            // A finished or interrupted voice recording, from its stream of
            // AAC frames into the `.m4a` the library keeps (DATA-04).
            "remuxVoice" -> {
                val from = inAppStorage(call.argument<String>("from"))
                val to = call.argument<String>("to")
                if (from == null || to == null || inAppStorage(File(to).parent) == null) {
                    result.success(false)
                } else replyAsync(result, ioExecutor) {
                    NexVoiceRemux.remux(from, File(to))
                }
            }
            // A voice note as it plays: itself, or a corrected copy for one
            // recorded before 1.99.92 (see NexVoiceRemux.playable).
            "playableVoice" -> {
                val path = inAppStorage(call.argument<String>("path"))
                if (path == null) {
                    result.success(call.argument<String>("path"))
                } else replyAsync(result, ioExecutor) {
                    NexVoiceRemux.playable(path, cacheDir).path
                }
            }
            // A breathing session keeps the display lit (Pause, 2.3.7).
            // Window-scoped: it lasts while Nex is on screen and needs no
            // permission.
            "keepScreenOn" -> {
                if (call.argument<Boolean>("on") == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            }
            "peekPending" -> result.success(nextCapture())
            // Which app installed this copy: a store that did owns its
            // updates, and the in-app updater stays out of its way (REL-01).
            "installSource" -> result.success(
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        packageManager.getInstallSourceInfo(packageName).installingPackageName
                    } else {
                        @Suppress("DEPRECATION")
                        packageManager.getInstallerPackageName(packageName)
                    }
                } catch (_: Exception) {
                    null
                }
            )
            // For feedback: which Android and which phone. Nothing that
            // identifies the person.
            "deviceInfo" -> result.success(mapOf(
                "release" to Build.VERSION.RELEASE,
                "manufacturer" to Build.MANUFACTURER,
                "model" to Build.MODEL,
            ))
            // Settings → Capture → "Capture from notifications" (W5.2).
            "setQuickCaptureNotification" -> {
                NexQuickCapture.setEnabled(this, call.argument<Boolean>("enabled") == true)
                result.success(null)
            }
            "ackPending" -> {
                val id = call.argument<String>("requestId")
                if (id != null) {
                    val acknowledgedUri = runCatching {
                        JSONObject(inbox.getString(id, null) ?: "{}").optString("uri")
                    }.getOrNull()?.takeIf { it.isNotEmpty() }
                    if (!inbox.edit().remove(id).commit()) {
                        result.error("inbox_write", "Could not acknowledge capture", null)
                        return@setMethodCallHandler
                    }
                    pending.remove(id)
                    synchronized(inboxClaimLock) { claimed.remove(id) }
                    if (acknowledgedUri != null && inbox.all.values.none {
                            runCatching { JSONObject(it as String).optString("uri") == acknowledgedUri }.getOrDefault(false)
                        }) {
                        runCatching { contentResolver.releasePersistableUriPermission(
                            Uri.parse(acknowledgedUri), Intent.FLAG_GRANT_READ_URI_PERMISSION) }
                    }
                    if (id.matches(Regex("[a-zA-Z0-9-]+"))) {
                        ioExecutor.execute {
                            synchronized(inboxCopyLock) {
                                File(filesDir, "share-inbox/$id").delete()
                            }
                        }
                    }
                }
                result.success(null)
            }
            "holdPending" -> {
                // "Later" leaves the exact share in the durable inbox without
                // charging an attempt or offering it again in this window.
                call.argument<String>("requestId")?.let {
                    synchronized(inboxClaimLock) {
                        deferred.add(it)
                        claimed.remove(it)
                    }
                }
                result.success(null)
            }
            "deferPending" -> {
                call.argument<String>("requestId")?.let {
                    deferred.add(it)
                    synchronized(inboxClaimLock) {
                        claimed.remove(it)
                        // Counted, so a share that can never be read again
                        // is let go after a few tries instead of failing
                        // under every later share.
                        inbox.getString(it, null)?.let { raw ->
                            runCatching {
                                val json = JSONObject(raw)
                                val tries = json.optString("attempts").toIntOrNull() ?: 0
                                json.put("attempts", (tries + 1).toString())
                                inbox.edit().putString(it, json.toString()).commit()
                            }
                        }
                    }
                }
                result.success(null)
            }
            // Fetch the file a share referred to, now that Dart has decided
            // it is worth having. Split from the share itself so that a file
            // over the limit costs a metadata query instead of a full copy.
            //
            // The read grant on a shared URI belongs to this Activity's task
            // and outlives the intent that carried it, so re-parsing the
            // string Dart was given reaches the same file. Off the main
            // thread: this is the copy, and it is the slow part.
            "copyShared" -> {
                val uri = call.argument<String>("uri")
                val id = call.argument<String>("requestId")
                replyAsync(result, ioExecutor) {
                    uri?.let { copySharedUri(Uri.parse(it), id) }
                }
            }
            // Which kind of window this is, asked before anything is drawn.
            // `NexBootstrapHost` paints nothing at all when the answer is
            // true, which is what keeps a share from flashing Nex over the
            // app the person was using.
            // The widgets re-render from the snapshot file Dart has just
            // written; this is only the nudge that tells them to look. One
            // explicit broadcast per provider — the same path a system update
            // takes, so there is one rendering code path and not two.
            "pushPlanWidget" -> {
                NexWidgetActions.refreshPlan(applicationContext)
                result.success(null)
            }
            "pushWidgets" -> {
                NexWidgetAppearance.save(
                    applicationContext,
                    call.argument<String>("locale"), call.argument<String>("accent"),
                    call.argument<String>("captureSecondary"), call.argument<Boolean>("solar") == true,
                )
                NexWidgetActions.refreshAll(applicationContext)
                // The quick-capture row and the tile speak the app's language
                // too (LOC-03): the row is re-posted if it is on, and the tile
                // is asked to redraw its label.
                NexQuickCapture.restore(applicationContext)
                runCatching {
                    TileService.requestListeningState(
                        applicationContext,
                        ComponentName(applicationContext, NexCaptureTileService::class.java),
                    )
                }
                result.success(null)
            }
            // Hands the sound, vibration and importance of a notification
            // channel back to the OS screen that owns them.
            //
            // Not an in-app picker, and not because one would be more work:
            // Android freezes a channel's sound the moment the channel
            // exists, and nothing an app does afterwards can change it. An
            // in-app list would appear to work, write a preference, and be
            // ignored by every notification after the first. The system
            // screen is also strictly better — it can offer every ringtone
            // on the device, which a bundled list never could.
            "openChannelSettings" -> {
                val channel = call.argument<String>("channel")
                if (channel.isNullOrEmpty()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                result.success(openChannelSettings(channel))
            }
            "openSecuritySettings" -> {
                startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                result.success(null)
            }
            "openAppSettings" -> {
                startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(Uri.parse("package:$packageName")))
                result.success(null)
            }
            "isShareWindow" -> result.success(closesAfterShare)
            // Say what happened to the share, and close the window if this is
            // the one that only existed to receive it.
            //
            // A toast rather than anything in the app, because by design
            // there is no app on screen to put it in — and because it has to
            // outlive this Activity by a couple of seconds. The text comes
            // from Dart: the app's language is a preference, and the platform
            // only knows the device's.
            "shareDone" -> {
                if (nextCapture() != null) {
                    result.success(false)
                    channel?.invokeMethod("onOsCapture", emptyMap<String, String>())
                    return@setMethodCallHandler
                }
                val message = call.argument<String>("message")
                if (!message.isNullOrBlank()) {
                    Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
                }
                // Answered before the window goes, so the reply cannot race
                // the engine being torn down with Dart still awaiting it.
                result.success(closesAfterShare)
                // `finish`, never `finishAndRemoveTask`: this Activity is
                // sitting in the *sharing* app's task, so removing the task
                // would close the app the person shared from.
                if (closesAfterShare) finish()
            }
            // Put the download in the shade, and keep the process alive
            // while it runs — see [DownloadService].
            //
            // Answers whether the platform took the job, because the Dart
            // side falls back to its own progress notification where there is
            // no service to run (Windows, where nothing suspends the process
            // and an ordinary notification was always enough).
            //
            // Started only while the service is down. Android 12 refuses to
            // start a foreground service from the background, and every
            // progress update after the first arrives from the background by
            // definition — that is the situation the service exists for — so
            // the rest only rewrite the notification, which nothing
            // restricts. A refused start is caught rather than fatal: the
            // worst case is the old behaviour.
            "downloadNotice" -> {
                val title = call.argument<String>("title").orEmpty()
                val percent = call.argument<Int>("percent") ?: 0
                val body = call.argument<String>("body")
                call.argument<String>("channel")?.let { DownloadService.channelName = it }
                call.argument<String>("channelAbout")?.let { DownloadService.channelAbout = it }
                if (DownloadService.running) {
                    DownloadService.update(this, title, percent, body)
                    result.success(true)
                } else {
                    val intent = Intent(this, DownloadService::class.java)
                        .putExtra(DownloadService.EXTRA_TITLE, title)
                        .putExtra(DownloadService.EXTRA_PERCENT, percent)
                        .putExtra(DownloadService.EXTRA_BODY, body)
                    val started = runCatching {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                    }.isSuccess
                    result.success(started)
                }
            }
            // Back on the home screen while an update is downloading. The
            // transfer runs in Dart, and Dart runs in this Activity's engine:
            // finishing the Activity took the engine — and the download —
            // with it, whatever the foreground service kept alive. Going to
            // the background instead is what Home does, and Home already
            // kept the download running.
            "moveTaskToBack" -> {
                result.success(moveTaskToBack(true))
            }
            "stopDownloadNotice" -> {
                runCatching { stopService(Intent(this, DownloadService::class.java)) }
                result.success(true)
            }
            // Whether the OS may capture what this window is showing.
            //
            // FLAG_SECURE is the only thing that blanks the recents thumbnail
            // and refuses a screenshot; there is no Flutter-side equivalent,
            // because the frame the system grabs is taken outside the app.
            // Set from Dart because the app lock it follows is a preference
            // Dart owns, and re-applied whenever that preference changes.
            //
            // Handlers run on the main thread, which is where a window flag
            // has to be set, so no hop is needed here.
            "setSecure" -> {
                if (call.argument<Boolean>("on") == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            }
            "appIcon" -> result.success(NexAppIcon.current(this))
            "setAppIcon" -> {
                val id = call.argument<String>("id")
                if (id == null || !NexAppIcon.set(this, id)) {
                    result.error("invalid_icon", "Unknown app icon", null)
                } else {
                    result.success(null)
                }
            }
            "copyPrivate" -> {
                val text = call.argument<String>("text")
                if (text == null || text.length > 10000) {
                    result.error("invalid_clip", "Invalid private clipboard value", null)
                } else {
                    try {
                        NexPrivateClipboard.copy(this, text)
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("clipboard_unavailable", "Private clipboard unavailable", null)
                    }
                }
            }
            "pickBackupFolder" -> {
                folderPicker = result
                startActivityForResult(NexBackupFolder.pickIntent(), NexBackupFolder.REQUEST)
            }
            "backupFolderReachable" -> {
                val uri = call.argument<String>("uri")
                result.success(uri != null && NexBackupFolder.reachable(this, Uri.parse(uri)))
            }
            "releaseBackupFolder" -> {
                call.argument<String>("uri")?.let { NexBackupFolder.release(this, Uri.parse(it)) }
                result.success(null)
            }
            "copyToBackupFolder" -> {
                val uri = call.argument<String>("uri")
                val path = call.argument<String>("path")
                val name = call.argument<String>("name")
                val keep = call.argument<Int>("keep") ?: 3
                if (uri == null || path == null || name == null) {
                    result.success("missing arguments")
                } else {
                    // A whole library through a provider can take a while.
                    // "ok" when the copy landed, otherwise what went wrong —
                    // never null, which is what a thrown error would become.
                    replyAsync(result, ioExecutor) {
                        runCatching {
                            NexBackupFolder.copyInto(this, Uri.parse(uri), File(path), name, keep)
                                ?: "ok"
                        }.getOrElse { "error: ${it.javaClass.simpleName}" }
                    }
                }
            }
            // The system's own "Save as" (Storage Access Framework): the
            // person picks the folder — Downloads, Documents, a cloud drive —
            // and a copy is written there. No storage permission is needed,
            // because the provider grants access to exactly that one file.
            "saveToDevice" -> {
                val path = call.argument<String>("path")
                val name = call.argument<String>("name")
                val mime = call.argument<String>("mimeType") ?: "application/octet-stream"
                // Only the app's own files (SEC-05): this channel takes a path
                // from Dart, and a path is all it takes to export a file.
                val source = inAppStorage(path)
                if (source == null || name == null || !source.isFile || saver != null) {
                    result.success("failed")
                } else {
                    saver = result
                    pendingSave = source
                    try {
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mime
                            putExtra(Intent.EXTRA_TITLE, name)
                        }, SAVE_REQUEST)
                    } catch (_: Exception) {
                        saver = null
                        pendingSave = null
                        result.success("failed")
                    }
                }
            }
            "pickFile" -> {
                if (picker != null) {
                    result.success(mapOf("error" to "unreadable"))
                } else {
                    picker = result
                    pickingBackup = call.argument<Boolean>("backup") == true
                    try {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            type = "*/*"; addCategory(Intent.CATEGORY_OPENABLE)
                        }, 9911)
                    } catch (_: Exception) {
                        picker = null
                        pickingBackup = false
                        result.success(mapOf("error" to "unreadable"))
                    }
                }
            }
            "pdfPage" -> {
                val path = call.argument<String>("path")
                val index = call.argument<Int>("index") ?: 0
                val width = call.argument<Int>("width") ?: 1400
                replyAsync(result) {
                    renderPdfPage(inAppStorage(path)?.path, index, width)
                }
            }
            "pdfPreview" -> {
                // Arguments are read here, on the main thread, so the call
                // object is never touched from the render thread.
                val path = call.argument<String>("path")
                val width = call.argument<Int>("width") ?: 1200
                val maxHeight = call.argument<Int>("maxHeight") ?: 960
                replyAsync(result) {
                    renderPdfPreview(inAppStorage(path)?.path, width, maxHeight)
                }
            }
            "videoPreview" -> {
                val path = call.argument<String>("path")
                val width = call.argument<Int>("width") ?: 1080
                replyAsync(result) { renderVideoPoster(inAppStorage(path)?.path, width) }
            }
            "shareText" -> {
                startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, call.argument<String>("text").orEmpty())
                }, null))
                result.success(null)
            }
            else -> result.notImplemented()
        }}
        handleIncoming(intent, live = false)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == NexBackupFolder.REQUEST) {
            val result = folderPicker.also { folderPicker = null } ?: return
            val uri = data?.data
            result.success(
                if (resultCode == RESULT_OK && uri != null) NexBackupFolder.keep(this, uri) else null
            )
            return
        }
        if (requestCode == SAVE_REQUEST) {
            val result = saver.also { saver = null } ?: return
            val source = pendingSave.also { pendingSave = null }
            val target = data?.data
            if (resultCode != RESULT_OK || target == null || source == null) {
                result.success("cancelled")
                return
            }
            replyAsync(result, ioExecutor) {
                runCatching {
                    val stream = runCatching {
                        contentResolver.openOutputStream(target, "wt")
                    }.getOrNull() ?: contentResolver.openOutputStream(target, "w")
                    requireNotNull(stream).use { out ->
                        source.inputStream().use { it.copyTo(out) }
                    }
                    "saved"
                }.getOrElse {
                    // Leave no empty file behind in the chosen folder.
                    runCatching {
                        android.provider.DocumentsContract.deleteDocument(contentResolver, target)
                    }
                    "failed"
                }
            }
            return
        }
        if (requestCode != 9911) return
        val result = picker.also { picker = null } ?: return
        val backup = pickingBackup.also { pickingBackup = false }
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        // The copy, not the answer, is what took the time. `copyUri` opens the
        // provider's stream and writes the whole file through to the cache —
        // seconds for a video, on the thread that draws the app, with Dart
        // awaiting the result anyway. Picking a large file froze the app until
        // the copy finished, and past five seconds that is the system's
        // "Nex isn't responding" dialog.
        replyAsync(result, ioExecutor) { copyUri(uri, backup = backup) }
    }

    override fun onNewIntent(intent: Intent) {
        captureRequestId = null
        super.onNewIntent(intent); setIntent(intent); handleIncoming(intent, live = true)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NexRecapSync.detach(flutterEngine)
        landscapeTilt?.dispose()
        landscapeTilt = null
        displayDiagnostics?.dispose()
        displayDiagnostics = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        synchronized(inboxClaimLock) { claimed.entries.removeAll { it.value === this } }
        // This Activity is recreated on a configuration change, and each one
        // brings its own executor. Without this, every rotation leaves a
        // parked thread behind. `shutdown`, not `shutdownNow`: work already
        // running finishes and posts its answer, which the reply guards
        // against a channel that has gone.
        waveformExecutor.shutdownNow()
        renderExecutor.shutdown()
        ioExecutor.shutdown()
        super.onDestroy()
    }

    // [live] is false from configureFlutterEngine: that path always means a
    // fresh FlutterEngine, whose Dart side has not called start() yet, so an
    // immediate onOsCapture push either lands nowhere or gets buffered and
    // replayed once Dart does register a handler — right before its own
    // takePending() call retrieves the same still-set [pending] and the
    // capture lands twice. Queuing only and letting takePending() collect it
    // is the one delivery that path needs. onNewIntent, by contrast, fires on
    // an Activity/engine that is already running with Dart's handler already
    // registered and its one takePending() call long since made, so a live
    // push is the only way that event is ever delivered at all.
    // Which extra is present decides text vs. file, not the MIME type: a file
    // manager sharing a .md (or any other text-based) file sends
    // ACTION_SEND with type="text/markdown" and the file in EXTRA_STREAM —
    // matching the old `type.startsWith("text/")` check just as a genuine
    // plain-text share does, but with no EXTRA_TEXT at all. That branch's
    // `getStringExtra(EXTRA_TEXT)` came back null, `?.let` never ran, and the
    // share vanished with nothing captured and no error.
    private fun handleIncoming(intent: Intent?, live: Boolean) {
        if (intent?.action == Intent.ACTION_PROCESS_TEXT) {
            // Selection may be a styled CharSequence (e.g. WhatsApp). Save
            // its words through exactly the same idempotent inbox as Share.
            // Return no replacement result: the source text is never edited,
            // whether EXTRA_PROCESS_TEXT_READONLY is true or false.
            val text = selectedTextForCapture(intent.action, intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT))
            if (text != null) enqueue(mapOf("type" to "shared_text", "text" to text), live)
            else if (closesAfterShare) finish()
            return
        }
        if (intent?.action == ACTION_TEXT_CAPTURE) {
            // The quick-capture notification's buttons say which kind; the
            // widget and the tile carry no mode and open the capture sheet.
            val mode = intent.getStringExtra(NexQuickCapture.EXTRA_CAPTURE_MODE)
            return enqueue(
                if (mode == null) mapOf("type" to "text_capture")
                else mapOf("type" to "text_capture", "mode" to mode),
                live,
            )
        }
        // A Timeline widget row: open that one note. The id is the only
        // payload and it only ever reaches Dart — the sheet that opens is the
        // same one a timeline tap opens, so the app lock, when it is on,
        // gates it exactly as it gates everything else.
        if (intent?.action == ACTION_OPEN_NOTE) {
            val id = intent.getStringExtra(EXTRA_NOTE_ID)
            if (!id.isNullOrBlank()) {
                return enqueue(mapOf("type" to "open_note", "id" to id), live)
            }
            return
        }
        // The Recap widget's refresh button. No payload: it is a request, not
        // data. The timeline answers it by forcing its own recap refresh,
        // which is the only place in the app that can ask a model anything.
        if (intent?.action == ACTION_REFRESH_RECAP) {
            return enqueue(mapOf("type" to "refresh_recap"), live)
        }
        // A widget tapped anywhere that is not one of its buttons. No errand
        // at all — the timeline simply has to be what the tap lands on.
        if (intent?.action == ACTION_OPEN_TIMELINE) {
            return enqueue(mapOf("type" to "open_timeline"), live)
        }
        // A Cycle widget: «Cycle» itself, opened by Dart behind the app lock
        // like every other route in.
        if (intent?.action == ACTION_OPEN_CYCLE) {
            return enqueue(mapOf("type" to "open_cycle"), live)
        }
        if (intent?.action == ACTION_OPEN_PLAN) {
            val id = intent.getStringExtra(EXTRA_PLAN_ENTRY_ID)
            val payload = mapOf("type" to "open_plan")
            return enqueue(if (id == null) payload else payload + ("id" to id), live)
        }
        // A file handed to Nex to open, rather than shared into it: a .md
        // tapped in a file manager, or Telegram's "Open in". Same payload as
        // a share and the same Dart path — the difference is only where the
        // URI is. ACTION_SEND carries it in EXTRA_STREAM; ACTION_VIEW is the
        // URI, in `data`.
        //
        // Opening is importing, deliberately. Nex has no file viewer and
        // building one to show somebody their own markdown for eight seconds
        // would be a screen with no second use. The file becomes a note, the
        // note is the viewer, and it is still there tomorrow — which is the
        // difference between an app you opened a file with and an app you
        // keep things in.
        if (intent?.action == Intent.ACTION_VIEW) {
            val opened = intent.data ?: return
            if (opened.scheme != "content" && opened.scheme != "file") return
            val openedType = intent.type.orEmpty()
            return enqueue(
                describeUri(opened) + (
                    "type" to if (openedType.startsWith("image/")) {
                        "shared_photo"
                    } else {
                        "shared_file"
                    }
                ),
                live,
            )
        }
        // Several files shared at once — three photos of one receipt, a
        // contract and its annex. They become one note: the first is the
        // note, the rest are attached to it (docs/14-attachments.md). Each
        // still travels alone, through the same inbox and the same
        // acknowledgement as a single share, so none of them can be lost
        // to another; what ties them is a group, the first one's request
        // id, which Dart looks up to find the note the others belong to.
        // If the first never became a note — refused as too large — the
        // others become notes of their own.
        if (intent?.action == Intent.ACTION_SEND_MULTIPLE) {
            val streams = intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                ?.filterNotNull().orEmpty()
            if (streams.isEmpty()) return
            // Stable across a re-delivery of this same intent, so the inbox
            // keys repeat and nothing is captured twice.
            val base = captureRequestId
                ?: UUID.randomUUID().toString().also { captureRequestId = it }
            val first = "$base-0"
            val words = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()
                ?.takeIf { it.isNotEmpty() }
            val at = System.currentTimeMillis()
            streams.forEachIndexed { index, uri ->
                val described = describeUri(uri)
                val kind = described["mimeType"].orEmpty().startsWith("image/")
                val item = described + mapOf(
                    "type" to if (kind) "shared_photo" else "shared_file",
                    "groupFirst" to first,
                ) + (if (index == 0 && words != null) mapOf("text" to words) else emptyMap())
                // In order: the inbox is taken oldest first, and the first
                // has to be a note before the others can be attached to it.
                enqueue(item, live && index == streams.lastIndex, "$base-$index", at + index)
            }
            return
        }
        if (intent?.action != Intent.ACTION_SEND) return
        val stream = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        if (stream == null) {
            intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.takeIf { it.isNotBlank() }?.let {
                enqueue(mapOf("type" to "shared_text", "text" to it), live)
            }
            return
        }

        val type = intent.type.orEmpty()
        val labelled = { data: Map<String, String> ->
            data + ("type" to if (type.startsWith("image/")) "shared_photo" else "shared_file")
        }

        // Pass metadata immediately; enqueue spools the file on the I/O thread
        // while the provider grant exists. Dart reuses that durable copy.
        //
        // The copy used to happen right here, and it was the whole cost of a
        // share. A two-gigabyte video was written through to the cache before
        // Dart was told the first thing about it, and only then measured and
        // refused: minutes of work to produce a message saying the work should
        // never have started. On the cold-start path it was worse than slow —
        // it ran inside `configureFlutterEngine`, so the launch that was
        // supposed to be showing a note sat on the splash screen until the
        // copy finished.
        //
        // The ordering that used to make this delicate is now free: `pending`
        // has to be set before Dart's `start()` calls `takePending` moments
        // later, and a metadata query is fast enough that the synchronous
        // path costs nothing.
        // Telegram, WhatsApp and most messengers send the words under a
        // video or a photo as EXTRA_TEXT beside the file. They become the
        // note's caption instead of being dropped.
        val words = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()?.takeIf { it.isNotEmpty() }
        val described = labelled(describeUri(stream))
        enqueue(if (words == null) described else described + ("text" to words), live)
    }

    private fun enqueue(
        value: Map<String, String>,
        live: Boolean,
        id: String? = null,
        receivedAt: Long = System.currentTimeMillis(),
    ) {
        val requestId = id ?: captureRequestId
            ?: UUID.randomUUID().toString().also { captureRequestId = it }
        val payload = value + mapOf("requestId" to requestId,
            "receivedAt" to receivedAt.toString())
        if (value["type"]?.startsWith("shared_") == true) {
            // Keep deliveries until Dart acknowledges the committed database row.
            // SharedPreferences is process-wide, including both Flutter engines.
            if (!inbox.edit().putString(requestId, JSONObject(payload).toString()).commit()) {
                pending[requestId] = payload
            }
            value["uri"]?.let { raw ->
                val uri = Uri.parse(raw)
                runCatching { contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
                // Start spooling immediately while the temporary grant exists.
                // copyShared uses the same executor and reuses the finished file.
                if ((value["size"]?.toLongOrNull() ?: -1L) <= MAX_ATTACHMENT_BYTES) {
                    ioExecutor.execute { runCatching { copySharedUri(uri, requestId) } }
                }
            }
        } else {
            pending[requestId] = payload
        }
        if (live) channel?.invokeMethod("onOsCapture", emptyMap<String, String>())
    }

    /**
     * The first page of a PDF as PNG bytes, or null when there is nothing to
     * show.
     *
     * No library for this on purpose. Android has rendered PDFs itself since
     * API 21 and this app's minimum is 24, while every Flutter PDF package
     * ships its own copy of PDFium — several megabytes added to the APK to do
     * what the platform already does. The trade is that this is Android only;
     * the Dart side treats a missing channel as "no preview here" and the file
     * row above it is unchanged either way.
     *
     * Rendered onto white first. A PDF page is paper: transparent wherever
     * nothing was drawn, which under a dark theme would come out as black text
     * on a black page.
     */
    /// [path] when it is inside the app's own storage, resolved; null
    /// otherwise (SEC-05). Paths reach these handlers from Dart, and the
    /// waveform reader's check is now every file handler's.
    private fun inAppStorage(path: String?): File? {
        if (path.isNullOrEmpty()) return null
        return try {
            val file = File(path).canonicalFile
            // Every root resolved the same way the path is. `dataDir` is
            // `/data/user/0/…`, a link to `/data/data/…`, so compared as it
            // was it never matched; and Dart's temporary folder is
            // `code_cache`, which is where a photo stripped of its location
            // and a note written out as Markdown wait to be saved — both
            // were refused, and "Save to device" said it could not.
            val roots = listOf(filesDir, cacheDir, codeCacheDir, File(applicationInfo.dataDir))
                .map { it.canonicalPath }
            if (roots.any { file.path.startsWith(it + File.separator) }) file else null
        } catch (_: Exception) {
            null
        }
    }

    private fun renderPdfPage(path: String?, index: Int, width: Int): Map<String, Any>? {
        if (path.isNullOrEmpty() || index < 0) return null
        val file = File(path)
        if (!file.isFile) return null
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
            PdfRenderer(fd).use { renderer ->
                if (index >= renderer.pageCount) return null
                renderer.openPage(index).use { page ->
                    if (page.width < 1 || page.height < 1) return null
                    // Bound BOTH dimensions through a pixel budget. An unusually
                    // tall page must not allocate an unbounded bitmap.
                    val scale = minOf(
                        width.coerceIn(200, 1600).toDouble() / page.width,
                        kotlin.math.sqrt(3_000_000.0 / (page.width.toDouble() * page.height)),
                        4096.0 / page.width,
                        4096.0 / page.height,
                    ).toFloat()
                    val bitmap = Bitmap.createBitmap(
                        (page.width * scale).toInt().coerceAtLeast(1),
                        (page.height * scale).toInt().coerceAtLeast(1),
                        Bitmap.Config.ARGB_8888,
                    )
                    try {
                        Canvas(bitmap).drawColor(Color.WHITE)
                        page.render(bitmap, null,
                            Matrix().apply { setScale(scale, scale) },
                            PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        val out = ByteArrayOutputStream()
                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                        return mapOf("bytes" to out.toByteArray(), "pageCount" to renderer.pageCount)
                    } finally {
                        bitmap.recycle()
                    }
                }
            }
        }
    }

    private fun renderPdfPreview(path: String?, width: Int, maxHeight: Int): ByteArray? {
        if (path.isNullOrEmpty()) return null
        val file = File(path)
        if (!file.isFile) return null
        val target = width.coerceIn(200, 2400)
        val cap = maxHeight.coerceIn(200, 4800)
        var descriptor: ParcelFileDescriptor? = null
        var renderer: PdfRenderer? = null
        var page: PdfRenderer.Page? = null
        var bitmap: Bitmap? = null
        return try {
            descriptor = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            renderer = PdfRenderer(descriptor)
            if (renderer.pageCount < 1) return null
            page = renderer.openPage(0)
            if (page.width < 1 || page.height < 1) return null
            // Only the band the caller is going to show, not the whole page.
            // A full A4 at this width is around 1200x1700, and a bitmap is
            // four bytes a pixel — eight megabytes to draw a thumbnail, on
            // devices that have better uses for them. The scale is the page's
            // own; the bitmap is simply shorter than the page, so what lands
            // in it is the top of it at the right size.
            val scale = target.toFloat() / page.width
            val full = (page.height * scale).toInt().coerceAtLeast(1)
            bitmap = Bitmap.createBitmap(target, minOf(full, cap), Bitmap.Config.ARGB_8888)
            Canvas(bitmap).drawColor(Color.WHITE)
            page.render(
                bitmap,
                null,
                Matrix().apply { setScale(scale, scale) },
                PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY,
            )
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        } catch (_: Exception) {
            // A file that is not a PDF, one that is encrypted, one Android's
            // own renderer will not open. The caller shows the file row and
            // says nothing about a preview, which is what it did before.
            null
        } finally {
            // Order matters — a renderer closed with a page still open throws
            // — and each close is guarded because a failure while cleaning up
            // must not become the answer to "can this file be previewed".
            bitmap?.recycle()
            runCatching { page?.close() }
            runCatching { renderer?.close() }
            runCatching { descriptor?.close() }
        }
    }

    /**
     * A frame of a video as JPEG bytes, or null when there is nothing to show.
     *
     * JPEG, unlike the PDF above, and the difference is the content rather
     * than a preference. A rendered page is mostly flat white with sharp
     * text, which is what PNG is good at; a frame of video is a photograph,
     * which is what it is worst at. The same 1080-wide frame is a few hundred
     * kilobytes as JPEG and several megabytes as PNG — and every one of those
     * bytes is copied across the method channel to be drawn at thumbnail
     * size.
     *
     * No library for this either, and for the same reason as the PDF above:
     * Android has pulled frames out of video since long before this app's
     * minimum, and the alternative is a codec plugin and a render surface to
     * produce one still picture.
     *
     * Which frame is a judgement, not an obvious answer. The very first is
     * what "cover" sounds like and is frequently black — a lot of video fades
     * in, and a phone camera's first frame is whatever the sensor had before
     * it settled. So this asks for one second in, which is past the fade on
     * nearly everything — except on a clip under two seconds, where a second
     * in may be the end of it, and the first frame is all there is.
     *
     * OPTION_CLOSEST_SYNC, not OPTION_CLOSEST: the former returns a keyframe
     * near the requested time, which is a decode; the latter walks forward
     * frame by frame to land exactly, which on a long video is a visible
     * stall for a picture nobody asked to be exact.
     */
    private fun renderVideoPoster(path: String?, width: Int): ByteArray? {
        if (path.isNullOrEmpty()) return null
        val file = File(path)
        if (!file.isFile) return null
        val target = width.coerceIn(120, 2160)
        val retriever = MediaMetadataRetriever()
        var frame: Bitmap? = null
        var scaled: Bitmap? = null
        return try {
            retriever.setDataSource(file.absolutePath)
            val durationMs = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
            val atUs = if (durationMs > 2_000L) 1_000_000L else 0L
            // The fallback is the first frame — black beats nothing, and a
            // clip whose keyframe layout defeats the seek still has one.
            val decoded = retriever.frameAt(atUs, target)
                ?: retriever.frameAt(0L, target)
                ?: return null
            frame = decoded
            // getScaledFrameAtTime already sized it; getFrameAtTime did not,
            // and a 4K frame is thirty-three megabytes of bitmap to hand
            // across the channel for something drawn at thumbnail size.
            val poster = if (decoded.width > target) {
                val height = (decoded.height.toLong() * target / decoded.width)
                    .toInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(decoded, target, height, true)
            } else {
                decoded
            }
            scaled = poster
            val out = ByteArrayOutputStream()
            // 85: the point on this curve where a still frame shown at
            // thumbnail size stops looking any better and the file keeps
            // getting bigger.
            poster.compress(Bitmap.CompressFormat.JPEG, 85, out)
            out.toByteArray()
        } catch (_: Exception) {
            // A file that is not a video, one in a codec this device has no
            // decoder for, a download that stopped halfway. The caller shows
            // the file row and says nothing about a cover, which is what it
            // did before.
            null
        } finally {
            // `scaled` is `frame` itself whenever no scaling was needed, so
            // recycling both would recycle one twice.
            if (scaled !== frame) scaled?.recycle()
            frame?.recycle()
            runCatching { retriever.release() }
        }
    }

    /**
     * The frame at [atUs], asked for at [target] pixels wide where the
     * platform can do the scaling itself.
     *
     * getScaledFrameAtTime arrived in API 27 and decodes straight into a
     * bitmap of the size asked for. Below that there is only getFrameAtTime,
     * which allocates the frame at the video's own resolution and leaves the
     * resizing to the caller.
     */
    private fun MediaMetadataRetriever.frameAt(atUs: Long, target: Int): Bitmap? {
        val option = MediaMetadataRetriever.OPTION_CLOSEST_SYNC
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            val width = extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH
            )?.toIntOrNull() ?: 0
            val height = extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT
            )?.toIntOrNull() ?: 0
            if (width < 1 || height < 1) {
                getFrameAtTime(atUs, option)
            } else {
                val scaledWidth = minOf(target, width)
                val scaledHeight = (height.toLong() * scaledWidth / width)
                    .toInt().coerceAtLeast(1)
                getScaledFrameAtTime(atUs, option, scaledWidth, scaledHeight)
            }
        } else {
            getFrameAtTime(atUs, option)
        }
    }

    private fun copySharedUri(uri: Uri, id: String?): String? = synchronized(inboxCopyLock) {
        if (id == null) return@synchronized copyUri(uri)?.get("path")
        if (!id.matches(Regex("[a-zA-Z0-9-]+"))) return@synchronized null
        // A queued spool may run after another engine already acknowledged it.
        if (!inbox.contains(id)) return@synchronized null
        val file = File(filesDir, "share-inbox/$id")
        if (file.isFile) return@synchronized file.path
        copyUri(uri, file)?.get("path")
    }

    private fun copyUri(
        uri: Uri, destination: File? = null, backup: Boolean = false,
    ): Map<String, String>? {
      return try {
        // An exported Activity must not copy its own private files on behalf
        // of another app, including through a symlink or our FileProvider.
        // External apps must use a provider grant, never our process's ability
        // to open arbitrary filesystem paths (including external/private roots).
        if (uri.scheme != "content") return null
        // The one exception is a file Nex itself handed to the share sheet
        // — its diagnostics, a note shared out — and then picked as the
        // target: that file sits in the share sheet's own folder and nowhere
        // else, and is read from there.
        val own = packageManager.resolveContentProvider(uri.authority ?: "", 0)
            ?.applicationInfo?.uid == applicationInfo.uid
        val sharedOut = if (own) ownSharedFile(uri) ?: return null else null
        val name = sharedOut?.name ?: runCatching { displayName(uri) }.getOrNull()
            ?: "shared-${System.currentTimeMillis()}"
        val mime = runCatching { contentResolver.getType(uri) }.getOrNull()
            ?: "application/octet-stream"
        val declaredSize = sharedOut?.length() ?: sizeOf(uri, useDescriptor = !backup)
        // A complete backup can contain a multi-gigabyte model. Its limit is
        // the available cache space, not the limit for a note attachment.
        val limit = if (backup) cacheDir.usableSpace else MAX_ATTACHMENT_BYTES
        val sizeError = if (backup) "storage" else "too_large"
        if (declaredSize > limit) {
            return mapOf("error" to sizeError, "filename" to name,
                         "size" to declaredSize.toString())
        }
        val extension = name.substringAfterLast('.', "").takeIf { it.matches(Regex("[A-Za-z0-9]{1,10}")) }
        val folder = if (backup) File(cacheDir, UUID.randomUUID().toString())
            else File(cacheDir, "shared")
        val out = destination ?: folder
            .resolve(UUID.randomUUID().toString() + (extension?.let { ".$it" } ?: ""))
        out.parentFile?.mkdirs()
        val partial = File(out.path + ".partial")
        try {
            (sharedOut?.inputStream() ?: contentResolver.openInputStream(uri))?.use { input ->
                FileOutputStream(partial).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        total += count
                        if (total > limit) {
                            return mapOf("error" to sizeError, "filename" to name,
                                         "size" to total.toString())
                        }
                        output.write(buffer, 0, count)
                    }
                    if (backup && declaredSize >= 0 && total != declaredSize) {
                        return mapOf("error" to "unreadable")
                    }
                    output.fd.sync()
                }
            } ?: return mapOf("error" to "unreadable")
            if (!partial.renameTo(out)) throw java.io.IOException("Could not retain attachment")
        } finally {
            partial.delete()
            if (backup && !out.isFile) folder.delete()
        }
        mapOf("path" to out.absolutePath, "filename" to name,
              "mimeType" to mime)
      } catch (_: Exception) { mapOf("error" to "unreadable") }
    }

    /**
     * The file behind one of Nex's own share-sheet URIs, or null for any
     * other URI of ours. share_plus copies what is shared into
     * `cache/share_plus/` and names it `content://<app>.flutter.share_provider/cache/<file>`;
     * only that folder is accepted, resolved, so no path can climb out of it.
     */
    private fun ownSharedFile(uri: Uri): File? {
        if (uri.authority != "$packageName.flutter.share_provider") return null
        val segments = uri.pathSegments
        if (segments.size < 2 || segments[0] != "cache") return null
        val folder = File(cacheDir, "share_plus").canonicalFile
        val file = File(folder, segments.drop(1).joinToString(File.separator)).canonicalFile
        return file.takeIf { it.isFile && it.path.startsWith(folder.path + File.separator) }
    }

    /**
     * Everything about a shared file that can be known without reading it.
     *
     * This is what a share now sends across, in place of a path to a copy
     * that had already been made. The size is the point of it: it is the one
     * fact that decides whether the file is worth copying at all, and asking
     * the provider for it is a cursor query rather than a transfer.
     *
     * [sizeOf] answers -1 when a provider will not say, which some do not.
     * Dart treats that as "measure it after copying", which is what it had to
     * do for every file before this existed.
     */
    /**
     * Opens the system's settings for one notification channel, falling back
     * to the app's notification settings and then to the app's own settings
     * page.
     *
     * Three levels because each one can fail for a reason that is not the
     * app's fault: channels only exist from Android 8, a launcher or a ROM
     * may have no activity for the channel screen at all, and the caller
     * needs a plain yes or no either way. Returning false lets Dart say
     * something rather than leaving a settings row that does nothing when
     * tapped.
     */
    private fun openChannelSettings(channel: String): Boolean {
        val intents = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            intents += Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, channel)
            intents += Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        }
        intents += Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.fromParts("package", packageName, null))
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try the next one down.
            }
        }
        return false
    }

    private fun describeUri(uri: Uri): Map<String, String> = mapOf(
        "uri" to uri.toString(),
        "filename" to (displayName(uri) ?: "shared-${System.currentTimeMillis()}"),
        "mimeType" to (contentResolver.getType(uri) ?: "application/octet-stream"),
        "size" to sizeOf(uri).toString(),
    )

    /** The provider's own byte count, or -1 when it will not give one. */
    private fun sizeOf(uri: Uri, useDescriptor: Boolean = true): Long {
        runCatching {
            contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use {
                if (it.moveToFirst() && !it.isNull(0)) return it.getLong(0)
            }
        }
        if (!useDescriptor) return -1L
        // Not every provider backs the OpenableColumns cursor. A descriptor
        // does not read the file either, and answers for most of the rest.
        return runCatching {
            contentResolver.openAssetFileDescriptor(uri, "r")?.use { it.length }
        }.getOrNull() ?: -1L
    }

    private fun displayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) return it.getString(0)
        }
        return uri.lastPathSegment
    }

    companion object {
        private const val MAX_ATTACHMENT_BYTES = 500L * 1024 * 1024
        private val inboxCopyLock = Any()
        private val inboxClaimLock = Any()
        private val claimed = mutableMapOf<String, MainActivity>()
        const val ACTION_TEXT_CAPTURE = "com.sanyzrn.nex.TEXT_CAPTURE"

        /**
         * The request code of the "Save to device" dialog. 9911 is the file
         * picker's and 9912 the backup folder's ([NexBackupFolder.REQUEST]).
         */
        private const val SAVE_REQUEST = 9913

        /** Sent by a Timeline widget row; carries [EXTRA_NOTE_ID]. */
        const val ACTION_OPEN_NOTE = "com.sanyzrn.nex.OPEN_NOTE"
        const val EXTRA_NOTE_ID = "note_id"

        /** Sent by the Recap widget's refresh button; carries nothing. */
        const val ACTION_REFRESH_RECAP = "com.sanyzrn.nex.REFRESH_RECAP"

        /**
         * Sent by a plain tap on any widget — a header, a background.
         *
         * It asks for nothing except the app, which is why the intent used to
         * have no action at all. That turned out to be the bug: with no
         * action there was nothing to tell Dart apart from an ordinary
         * launcher launch, so nothing told the timeline to come forward, and
         * Android resumed the task exactly as it was left. A tap on the brief
         * landed in Settings if that is where the app had last been.
         *
         * The launcher icon keeps its own actionless intent. Resuming where
         * you left off is right for the icon and wrong for a widget: one says
         * "back to Nex", the other says "this thing here".
         */
        const val ACTION_OPEN_TIMELINE = "com.sanyzrn.nex.OPEN_TIMELINE"

        /** Sent by a tap on either Cycle widget; carries nothing. */
        const val ACTION_OPEN_CYCLE = "com.sanyzrn.nex.OPEN_CYCLE"
        const val ACTION_OPEN_PLAN = "com.sanyzrn.nex.OPEN_PLAN"
        const val EXTRA_PLAN_ENTRY_ID = "plan_entry_id"
    }
}
