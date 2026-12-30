package com.petdose.petdose

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.petdose.petdose/home_widget"
        const val PREFS_NAME = "petdose_widget_prefs"
        const val KEY_PET_NAME = "pet_name"
        const val KEY_PROGRESS = "progress"
        const val KEY_NEXT_DOSE = "next_dose"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateWidget") {
                val petName = call.argument<String>("petName") ?: "PetDose"
                val completed = call.argument<Int>("completedCount") ?: 0
                val total = call.argument<Int>("totalCount") ?: 0
                val nextDose = call.argument<String>("nextDoseSummary")
                    ?: "오늘 투약을 확인해보세요"

                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit()
                    .putString(KEY_PET_NAME, petName)
                    .putString(KEY_PROGRESS, "$completed/$total 완료")
                    .putString(KEY_NEXT_DOSE, nextDose)
                    .apply()

                val manager = AppWidgetManager.getInstance(this)
                val ids = manager.getAppWidgetIds(
                    ComponentName(this, PetDoseWidgetProvider::class.java)
                )
                if (ids.isNotEmpty()) {
                    val intent = Intent(this, PetDoseWidgetProvider::class.java).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    }
                    sendBroadcast(intent)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
