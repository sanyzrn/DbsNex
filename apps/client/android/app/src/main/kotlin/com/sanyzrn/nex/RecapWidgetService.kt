package com.sanyzrn.nex

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/**
 * Lines of the Recap widget's brief, one row each.
 *
 * A list rather than one TextView so a brief longer than the widget scrolls
 * instead of being cut off — RemoteViews offer no scrolling container but a
 * collection. The factory re-reads the snapshot on every data-set change.
 * Its rows stay visible when the provider relabels a recap as previous.
 */
class RecapWidgetService : RemoteViewsService() {

    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        Factory(applicationContext)

    companion object {
        fun intent(context: Context): Intent =
            Intent(context, RecapWidgetService::class.java)
    }

    private class Factory(private val context: Context) : RemoteViewsFactory {

        @Volatile private var lines: List<String> = emptyList()
        @Volatile private var direction = NexWidgetAppearance.localized(context)
            .resources.configuration.layoutDirection

        override fun onCreate() {}

        override fun onDataSetChanged() {
            direction = NexWidgetAppearance.localized(context).resources.configuration.layoutDirection
            val snapshot = NexRecapWidgetCache.read(context)
            lines = if (snapshot == null || snapshot.appLock) {
                emptyList()
            } else {
                snapshot.recap
                    .lines().map { it.trimEnd() }.filter { it.isNotBlank() }
            }
        }

        override fun onDestroy() {
            lines = emptyList()
        }

        override fun getCount(): Int = lines.size

        override fun getViewAt(position: Int): RemoteViews {
            val line = lines.getOrNull(position).orEmpty()
            val views = RemoteViews(context.packageName, R.layout.widget_recap_row)
            views.setInt(R.id.nex_recap_row, "setLayoutDirection", direction)
            views.setTextViewText(R.id.nex_recap_row, line)
            // A tap on a line opens the app, as a tap anywhere else on the
            // widget does; the template is set by the provider.
            views.setOnClickFillInIntent(R.id.nex_recap_row, Intent())
            return views
        }

        override fun getLoadingView(): RemoteViews? = null

        override fun getViewTypeCount(): Int = 1

        override fun getItemId(position: Int): Long = position.toLong()

        override fun hasStableIds(): Boolean = false
    }
}
