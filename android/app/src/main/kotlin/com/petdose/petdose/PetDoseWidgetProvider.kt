package com.petdose.petdose

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class PetDoseWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences(
            MainActivity.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val petName = prefs.getString(MainActivity.KEY_PET_NAME, "PetDose") ?: "PetDose"
        val progress = prefs.getString(MainActivity.KEY_PROGRESS, "오늘 투약 확인") ?: "오늘 투약 확인"
        val nextDose = prefs.getString(
            MainActivity.KEY_NEXT_DOSE,
            "탭하여 오늘의 투약을 원탭 완료하세요"
        ) ?: "탭하여 오늘의 투약을 원탭 완료하세요"

        val launchIntent = Intent(context, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.petdose_widget).apply {
                setTextViewText(R.id.widget_pet_name, "$petName · 오늘 투약")
                setTextViewText(R.id.widget_progress, progress)
                setTextViewText(R.id.widget_next_dose, nextDose)
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
