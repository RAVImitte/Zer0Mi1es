package com.example.zer0mi1es

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/** The home-screen widget. Runs every half hour, and whenever the app has news. */
class PartnerWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        draw(context, appWidgetManager, appWidgetIds, widgetData)
        WidgetWorker.refreshIfOld(context, widgetData)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        // Newer phones pick the right layout by themselves.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) redraw(context)
    }

    companion object {
        fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, PartnerWidgetProvider::class.java),
            )
            draw(context, manager, ids, HomeWidgetPlugin.getData(context))
        }

        private fun draw(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
            data: SharedPreferences,
        ) {
            if (ids.isEmpty()) return
            val views = WidgetViews(context, data)
            for (id in ids) {
                manager.updateAppWidget(id, views.build(manager.getAppWidgetOptions(id)))
            }
        }
    }
}
