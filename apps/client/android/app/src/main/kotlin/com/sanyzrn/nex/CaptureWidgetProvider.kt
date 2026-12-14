package com.sanyzrn.nex

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews

/** Existing one-cell instances stay usable; two-cell instances show a pair. */
class CaptureWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) {
            manager.updateAppWidget(id, views(context, manager.getAppWidgetOptions(id)))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        newOptions: Bundle?,
    ) {
        manager.updateAppWidget(id, views(context, newOptions ?: manager.getAppWidgetOptions(id)))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_LOCALE_CHANGED) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
        }
    }

    private fun views(context: Context, options: Bundle): RemoteViews {
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 48)
        val display = NexWidgetAppearance.localized(context)
        if (width in 1 until 96) return singleTile(context, display)
        val modes = if (width >= 200) MODES else listOf(
            MODES.first(),
            MODES.firstOrNull { it.mode == NexWidgetAppearance.captureSecondary(context) }
                ?: MODES[1],
        )
        val views = RemoteViews(context.packageName, R.layout.widget_capture_shortcuts)
        views.setInt(R.id.nex_quick_capture_root, "setLayoutDirection",
            display.resources.configuration.layoutDirection)
        views.removeAllViews(R.id.nex_quick_capture_root)
        val accent = NexWidgetAppearance.iconAccent(context)
        for (mode in modes) {
            val button = RemoteViews(context.packageName, R.layout.widget_capture_shortcut)
            button.setImageViewResource(R.id.nex_quick_capture_icon, mode.icon)
            NexWidgetAppearance.applyTint(button, R.id.nex_quick_capture_icon, accent)
            button.setTextViewText(R.id.nex_quick_capture_label, display.getString(mode.label))
            button.setViewVisibility(R.id.nex_quick_capture_label,
                if (height >= 46 && width >= modes.size * 52) View.VISIBLE else View.GONE)
            button.setContentDescription(R.id.nex_quick_capture_button, display.getString(mode.description))
            button.setOnClickPendingIntent(R.id.nex_quick_capture_button, NexWidgetActions.capture(context, mode.mode))
            views.addView(R.id.nex_quick_capture_root, button)
        }
        return views
    }

    private fun singleTile(context: Context, display: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.capture_widget)
        val accent = NexWidgetAppearance.accent(context)
        NexWidgetAppearance.applyTint(views, R.id.nex_widget_capture_fill, accent)
        val foreground = accent?.let { NexWidgetAppearance.foreground(it) }
            ?: context.getColor(R.color.nex_widget_on_accent)
        NexWidgetAppearance.applyTint(views, R.id.nex_widget_capture_plus, foreground)
        views.setContentDescription(R.id.nex_widget_capture_root, display.getString(R.string.widget_a11y_capture_note))
        views.setOnClickPendingIntent(R.id.nex_widget_capture_root, NexWidgetActions.textCapture(context))
        return views
    }

    private data class Shortcut(val mode: String, val label: Int, val description: Int, val icon: Int)

    private companion object {
        val MODES = listOf(
            Shortcut(NexQuickCapture.MODE_TEXT, R.string.widget_type_text, R.string.widget_a11y_capture_note, R.drawable.nex_widget_ic_type_text),
            Shortcut(NexQuickCapture.MODE_VOICE, R.string.widget_type_voice, R.string.widget_a11y_capture_voice, R.drawable.nex_widget_ic_type_voice),
            Shortcut(NexQuickCapture.MODE_PHOTO, R.string.widget_type_photo, R.string.widget_a11y_capture_camera, R.drawable.nex_widget_ic_camera),
            Shortcut(NexQuickCapture.MODE_CHECKLIST, R.string.widget_type_checklist, R.string.widget_a11y_capture_checklist, R.drawable.nex_widget_ic_type_checklist),
        )
    }
}
