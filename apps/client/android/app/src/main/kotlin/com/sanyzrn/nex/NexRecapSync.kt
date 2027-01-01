package com.sanyzrn.nex

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Requests from both Flutter engines are serialized on Android's main looper. */
internal object NexRecapSync {
    private val channels = mutableMapOf<FlutterEngine, MethodChannel>()
    private var owner: FlutterEngine? = null
    private var next = 0L
    private var signature = ""
    var widgetBusy = false
        private set

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "nex/recap_sync")
        channels[engine] = channel
        channel.setMethodCallHandler { call, result ->
            val number = (call.arguments as? Number)?.toLong()
            when (call.method) {
                "begin" -> {
                    if (widgetBusy || owner != null || number != NexRecapWidgetCache.currentRecapAt(app)) {
                        result.success(null)
                    } else {
                        signature = NexRecapWidgetCache.settings(app)
                        owner = engine
                        next++
                        result.success(next)
                    }
                }
                "valid" -> result.success(owner === engine && number == next &&
                    signature == NexRecapWidgetCache.settings(app) && !NexRecapWidgetCache.restoring(app))
                "end" -> {
                    if (owner === engine && number == next) owner = null
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun detach(engine: FlutterEngine) {
        channels.remove(engine)?.setMethodCallHandler(null)
        if (owner === engine) owner = null
    }

    fun busy() = owner != null || widgetBusy

    fun beginWidget(context: Context): Boolean {
        if (busy()) return false
        widgetBusy = true
        runCatching { NexWidgetActions.redrawRecap(context) }
        return true
    }

    fun finishWidget(context: Context, changed: Boolean) {
        widgetBusy = false
        runCatching { NexWidgetActions.redrawRecap(context) }
        if (changed) channels.values.toList().forEach {
            runCatching { it.invokeMethod("changed", null) }
        }
    }
}
