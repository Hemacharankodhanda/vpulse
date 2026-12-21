package com.vitap.pulse.vitap_pulse

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class TimetableWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        updateAllWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        private const val PREFS_NAME = "vitap_pulse_widget_prefs"
        private const val KEY_STATUS = "widget_status"
        private const val KEY_COURSE = "widget_course"
        private const val KEY_ROOM = "widget_room"
        private const val KEY_TIME = "widget_time"

        fun saveAndUpdate(
            context: Context,
            status: String,
            course: String,
            room: String,
            time: String,
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString(KEY_STATUS, status)
                .putString(KEY_COURSE, course)
                .putString(KEY_ROOM, room)
                .putString(KEY_TIME, time)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, TimetableWidgetProvider::class.java),
            )
            if (ids.isNotEmpty()) {
                updateAllWidgets(context, manager, ids)
            }
        }

        private fun updateAllWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val status = prefs.getString(KEY_STATUS, "NEXT CLASS") ?: "NEXT CLASS"
            val course = prefs.getString(KEY_COURSE, "No upcoming classes") ?: "No upcoming classes"
            val room = prefs.getString(KEY_ROOM, "") ?: ""
            val time = prefs.getString(KEY_TIME, "Open VIT-AP Pulse to sync") ?: "Open VIT-AP Pulse to sync"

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
}
