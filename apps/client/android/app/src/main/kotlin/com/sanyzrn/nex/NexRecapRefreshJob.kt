package com.sanyzrn.nex

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import android.text.format.DateFormat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Non-exported. The launcher can only send this through our own PendingIntent. */
class NexRecapRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION -> NexRecapRefreshJob.enqueue(context)
            Intent.ACTION_MY_PACKAGE_REPLACED -> NexWidgetActions.redrawRecap(context)
        }
    }

    companion object {
        const val ACTION = "com.sanyzrn.nex.REFRESH_RECAP_IN_BACKGROUND"
    }
}

/** Android owns the job, not the widget receiver or a visible Activity. */
class NexRecapRefreshJob : JobService() {
    private val main = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var published = false
    private var params: JobParameters? = null
    private var channel: MethodChannel? = null
    private val timeout = Runnable { finish() }

    override fun onStartJob(parameters: JobParameters): Boolean {
        val age = SystemClock.elapsedRealtime() - parameters.extras.getLong("requestedAt", -1)
        if (params != null) return false
        if (age !in 0L..120_000L || !hasWidget(this) ||
            parameters.extras.getLong("knownAt", -1) != NexRecapWidgetCache.currentRecapAt(this)) {
            NexWidgetActions.redrawRecap(this)
            return false
        }
        if (!NexRecapWidgetCache.canRefresh(this)) {
            NexWidgetActions.redrawRecap(this)
            return false
        }
        val start = System.currentTimeMillis()
        val signature = NexRecapWidgetCache.settings(this)
        if (!NexRecapSync.beginWidget(this)) return false
        published = false
        params = parameters
        // Starting the engine can take longer than JobScheduler's callback
        // deadline on a cold process. Return from onStartJob first.
        main.post {
            if (params !== parameters) return@post
            try {
                val worker = FlutterEngine(applicationContext)
                engine = worker
                fun allowed() = params === parameters &&
                    hasWidget(this) && NexRecapWidgetCache.canRefresh(this) &&
                    NexRecapWidgetCache.settings(this) == signature
                channel = MethodChannel(worker.dartExecutor.binaryMessenger, CHANNEL).apply {
                    setMethodCallHandler { call, result ->
                        when (call.method) {
                            "display" -> result.success(if (allowed()) mapOf(
                                "language" to NexWidgetAppearance.localized(this@NexRecapRefreshJob)
                                    .resources.configuration.locales[0].language,
                                "clock24" to DateFormat.is24HourFormat(this@NexRecapRefreshJob),
                            ) else null)
                            "allowed" -> result.success(allowed())
                            "publish" -> {
                                val text = call.argument<String>("text")
                                val until = call.argument<Number>("validUntil")?.toLong()
                                if (!published && allowed() && text != null && until != null &&
                                    NexRecapWidgetCache.write(
                                        this@NexRecapRefreshJob, text, until, start, signature,
                                        call.argument<String>("date").orEmpty(),
                                        call.argument<String>("source").orEmpty(),
                                        call.argument<Boolean>("habits") ?: true,
                                        call.argument<Boolean>("local") ?: false,
                                    )) {
                                    published = true
                                }
                                result.success(null)
                            }
                            "finished" -> {
                                result.success(null)
                                main.post { if (params === parameters) finish() }
                            }
                            else -> result.notImplemented()
                        }
                    }
                }
                val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
                worker.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(bundle, "nexWidgetRecapMain")
                )
            } catch (_: Exception) {
                finish()
            }
        }
        main.postDelayed(timeout, 100_000L)
        return true
    }

    override fun onStopJob(parameters: JobParameters): Boolean {
        if (params === parameters) clear()
        // A refresh is one tap, not a periodic job. Never replay a model call.
        return false
    }

    override fun onDestroy() {
        clear()
        super.onDestroy()
    }

    private fun finish() {
        val completed = params ?: return
        clear()
        jobFinished(completed, false)
    }

    private fun clear() {
        main.removeCallbacks(timeout)
        if (params != null) NexRecapSync.finishWidget(this, published)
        params = null
        channel?.setMethodCallHandler(null)
        channel = null
        val worker = engine
        engine = null
        runCatching { worker?.destroy() }
    }

    companion object {
        private const val CHANNEL = "nex/widget_recap_job"
        private const val JOB_ID = 0x4E650040

        private fun hasWidget(context: Context): Boolean =
            AppWidgetManager.getInstance(context)?.getAppWidgetIds(
                ComponentName(context, RecapWidgetProvider::class.java)
            )?.isNotEmpty() == true

        fun enqueue(context: Context) {
            if (NexRecapSync.busy() || !hasWidget(context)) return
            if (!NexRecapWidgetCache.canRefresh(context)) {
                NexWidgetActions.redrawRecap(context)
                return
            }
            val jobs = context.getSystemService(JobScheduler::class.java) ?: return
            if (jobs.getPendingJob(JOB_ID) != null) return
            val extras = PersistableBundle().apply {
                putLong("requestedAt", SystemClock.elapsedRealtime())
                putLong("knownAt", NexRecapWidgetCache.currentRecapAt(context))
            }
            fun builder() = JobInfo.Builder(JOB_ID, ComponentName(context, NexRecapRefreshJob::class.java))
                .setExtras(extras)
            // User taps should run promptly. If expedited quota is exhausted,
            // use ordinary Android scheduling, not a foreground Activity.
            val expedited = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                runCatching { jobs.schedule(builder().setExpedited(true).build()) }
                    .getOrNull() == JobScheduler.RESULT_SUCCESS
            if (!expedited) runCatching { jobs.schedule(builder().setOverrideDeadline(0).build()) }
        }
    }
}
