package com.vitap.pulse.vitap_pulse

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class TimetableWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val status = widgetData.getString("widget_status", "NEXT CLASS") ?: "NEXT CLASS"
        val course = widgetData.getString("widget_course", "No upcoming classes") ?: "No upcoming classes"
        val room = widgetData.getString("widget_room", "") ?: ""
        val time = widgetData.getString("widget_time", "Open VIT-AP Pulse to sync") ?: "Open VIT-AP Pulse to sync"

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.timetable_widget).apply {
                setTextViewText(R.id.widget_status, status)
                setTextViewText(R.id.widget_course, course)
                setTextViewText(R.id.widget_time, time)
                if (room.isBlank()) {
                    setViewVisibility(R.id.widget_room, View.GONE)
                } else {
                    setViewVisibility(R.id.widget_room, View.VISIBLE)
                    setTextViewText(R.id.widget_room, room)
                }
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
