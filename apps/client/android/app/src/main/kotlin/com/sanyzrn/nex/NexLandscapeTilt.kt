package com.sanyzrn.nex

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

/** Gravity in screen coordinates. No sensor runs without a visible, playing scene. */
internal class NexLandscapeTilt(private val activity: Activity, messenger: BinaryMessenger) :
    EventChannel.StreamHandler, SensorEventListener {
    private val channel = EventChannel(messenger, "nex/landscape_tilt")
    private val sensors by lazy {
        activity.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    }
    private var sink: EventChannel.EventSink? = null

    init {
        channel.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val manager = sensors
        val sensor = manager?.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: manager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        // The painter interpolates between samples at the display refresh rate.
        if (manager != null && sensor != null && manager.registerListener(this, sensor, 40_000)) {
            sink = events
        } else {
            events.endOfStream()
        }
    }

    override fun onCancel(arguments: Any?) {
        if (sink != null) sensors?.unregisterListener(this)
        sink = null
    }

    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        val events = sink ?: return
        val rotation = activity.windowManager.defaultDisplay.rotation
        val x = event.values[0].toDouble()
        val y = event.values[1].toDouble()
        val (right, up) = when (rotation) {
            Surface.ROTATION_90 -> -y to x
            Surface.ROTATION_180 -> -x to -y
            Surface.ROTATION_270 -> y to -x
            else -> x to y
        }
        events.success(listOf(right, up, event.values[2].toDouble(), rotation))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    fun dispose() {
        onCancel(null)
        channel.setStreamHandler(null)
    }
}
