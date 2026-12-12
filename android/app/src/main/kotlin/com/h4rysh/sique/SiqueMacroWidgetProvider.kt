package com.h4rysh.sique

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class SiqueMacroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val ownedIds = appWidgetManager.getAppWidgetIds(
            ComponentName(context, SiqueMacroWidgetProvider::class.java)
        ).toSet()
        val validIds = appWidgetIds.filter { ownedIds.contains(it) }.toIntArray()
        if (validIds.isNotEmpty()) {
            updateAllWidgets(context, appWidgetManager, validIds)
        }
    }

    companion object {
        private const val PREFS_NAME = "sique_macro_widget_prefs"

        private fun todayKey(): String =
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

        fun saveAndRefresh(
            context: Context,
            caloriesRemaining: Int,
            proteinRemaining: Int,
            carbsRemaining: Int,
            fatRemaining: Int
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putInt("kcal", caloriesRemaining)
                .putInt("p", proteinRemaining)
                .putInt("c", carbsRemaining)
                .putInt("f", fatRemaining)
                .putString("updated_date", todayKey())
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, SiqueMacroWidgetProvider::class.java)
            )
            if (ids.isNotEmpty()) {
                updateAllWidgets(context, manager, ids)
            }
        }

        fun clearAndRefresh(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .clear()
                .commit()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, SiqueMacroWidgetProvider::class.java)
            )
            if (ids.isNotEmpty()) {
                updateAllWidgets(context, manager, ids)
            }
        }

        private fun formatMacro(value: Int): String =
            if (value < 0) "+${-value}g" else "${value}g"

        private fun updateAllWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val savedDate = prefs.getString("updated_date", null)
            val isCleared = savedDate == null
            val isStaleDay = savedDate != null && savedDate != todayKey()
            val kcal = prefs.getInt("kcal", 0)
            val p = prefs.getInt("p", 0)
            val c = prefs.getInt("c", 0)
            val f = prefs.getInt("f", 0)

            val launchIntent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.sique_macro_widget)
                if (isCleared) {
                    views.setTextViewText(R.id.widget_calories, "Sique")
                    views.setTextViewText(R.id.widget_macros, "Open Sique to sign in")
                } else if (isStaleDay) {
                    views.setTextViewText(R.id.widget_calories, "New Day")
                    views.setTextViewText(R.id.widget_macros, "Open Sique to refresh targets")
                } else {
                    val calText = if (kcal < 0) "+${-kcal} kcal over" else "$kcal kcal left"
                    views.setTextViewText(R.id.widget_calories, calText)
                    views.setTextViewText(
                        R.id.widget_macros,
                        "P ${formatMacro(p)} · C ${formatMacro(c)} · F ${formatMacro(f)}"
                    )
                }
                views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
