package com.jiny.hmlove

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class HMLoveSmallWidgetProvider : AppWidgetProvider() {
    private fun launchAppIntent(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        return PendingIntent.getActivity(
            context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun buildSmallWidgetViews(
        context: Context,
        prefs: android.content.SharedPreferences
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_couple_small)

        views.setOnClickPendingIntent(R.id.widget_root, launchAppIntent(context))
        views.setOnClickPendingIntent(
            R.id.widget_settings_btn,
            widgetSettingsPendingIntent(context)
        )

        runCatching { applyCoupleContent(context, views, prefs) }

        return views
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val prefs = HomeWidgetPlugin.getData(context)
            val isConnected = widgetHasSession(prefs)

            if (!isConnected) {
                val views = buildNotConnectedWidgetViews(context, prefs, launchAppIntent(context))
                appWidgetManager.updateAppWidget(appWidgetId, views)
                continue
            }

            appWidgetManager.updateAppWidget(appWidgetId, buildSmallWidgetViews(context, prefs))
        }
    }
}
