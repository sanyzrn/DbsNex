package com.sanyzrn.nex

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.icu.text.DateFormat as IcuDateFormat
import android.icu.util.ULocale
import android.os.Build
import android.os.Bundle
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import java.util.Date

class PlanWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        if (ids.isEmpty()) return
        val today = PlanWidgetDay.read(context, System.currentTimeMillis())
        for (id in ids) {
            manager.updateAppWidget(id, views(context, manager.getAppWidgetOptions(id), today))
        }
        armClock(context, today.nextUpdate)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        newOptions: Bundle?,
    ) {
        val today = PlanWidgetDay.read(context, System.currentTimeMillis())
        manager.updateAppWidget(id, views(context, newOptions ?: manager.getAppWidgetOptions(id), today))
        armClock(context, today.nextUpdate)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(clockIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action !in CLOCK_ACTIONS) return
        val manager = AppWidgetManager.getInstance(context) ?: return
        onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
    }

    private fun views(context: Context, options: Bundle, today: PlanWidgetDay): RemoteViews {
        val display = NexWidgetAppearance.localized(context)
        val views = RemoteViews(context.packageName, R.layout.widget_plan)
        views.setInt(R.id.nex_plan_root, "setLayoutDirection", display.resources.configuration.layoutDirection)
        val locale = display.resources.configuration.locales[0]
        val language = if (locale.language == "fa") "fa" else "en"
        val calendar = if (NexWidgetAppearance.solar(context)) "persian" else "gregorian"
        val date = today.dates[language] ?: IcuDateFormat.getDateInstance(
            IcuDateFormat.MEDIUM, ULocale("${locale.language}@calendar=$calendar"),
        ).format(Date(today.now))
        val heading = display.getString(R.string.widget_plan_label)
        views.setTextViewText(R.id.nex_plan_heading, heading)
        views.setTextViewText(R.id.nex_plan_date, date)
        views.setContentDescription(R.id.nex_plan_header,
            display.getString(R.string.widget_plan_open, heading, date))
        views.setOnClickPendingIntent(R.id.nex_plan_header, NexWidgetActions.openPlan(context))
        views.removeAllViews(R.id.nex_plan_rows)

        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 192)
        val capacity = if (height <= 0) 3 else ((height - 48) / 48).coerceIn(0, 3)
        val visible = today.rows.take(capacity)
        val message = when {
            today.locked -> R.string.widget_plan_locked
            today.dates.isEmpty() -> R.string.widget_plan_refresh
            today.rows.isEmpty() -> R.string.widget_plan_empty
            visible.isEmpty() -> R.string.widget_plan_compact
            else -> null
        }
        views.setViewVisibility(R.id.nex_plan_message, if (message == null) View.GONE else View.VISIBLE)
        if (message != null) {
            views.setTextViewText(R.id.nex_plan_message, display.getString(message))
            views.setOnClickPendingIntent(R.id.nex_plan_message, NexWidgetActions.openPlan(context))
        }
        val timeFormat = DateFormat.getTimeFormat(display)
        for (entry in visible) {
            val row = RemoteViews(context.packageName, R.layout.widget_plan_row)
            val time = timeFormat.format(Date(entry.at))
            val type = display.getString(entry.label)
            val title = entry.title
            row.setTextViewText(R.id.nex_plan_row_time, time)
            row.setTextViewText(R.id.nex_plan_row_primary, title.ifBlank { type })
            row.setTextViewText(R.id.nex_plan_row_type, type)
            row.setViewVisibility(R.id.nex_plan_row_type, if (title.isBlank()) View.GONE else View.VISIBLE)
            row.setContentDescription(R.id.nex_plan_row, listOf(time, type, title)
                .filter { it.isNotBlank() }.joinToString(display.getString(R.string.widget_spoken_separator)))
            row.setOnClickPendingIntent(R.id.nex_plan_row, NexWidgetActions.openPlan(context, entry.id))
            views.addView(R.id.nex_plan_rows, row)
        }
        return views
    }

    /** One alarm for the whole provider, at the next row change or local midnight. */
    private fun armClock(context: Context, at: Long) {
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        val intent = clockIntent(context)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()) {
            try {
                manager.setExact(AlarmManager.RTC, at, intent)
                return
            } catch (_: SecurityException) {
                // Access can be revoked between the check and scheduling.
            }
        }
        manager.set(AlarmManager.RTC, at, intent)
    }

    private fun clockIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 0, Intent(context, PlanWidgetProvider::class.java).setAction(ACTION_CLOCK),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private companion object {
        const val ACTION_CLOCK = "com.sanyzrn.nex.PLAN_WIDGET_CLOCK"
        val CLOCK_ACTIONS = setOf(
            ACTION_CLOCK, Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_LOCALE_CHANGED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
        )
    }
}
