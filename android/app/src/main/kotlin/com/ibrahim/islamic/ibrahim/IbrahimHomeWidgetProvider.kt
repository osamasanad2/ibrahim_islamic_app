package com.ibrahim.islamic.ibrahim

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

class IbrahimHomeWidgetProvider : AppWidgetProvider() {

    private data class DailyAyah(val text: String, val surah: String)

    companion object {
        private val dailyAyahs = arrayOf(
            DailyAyah("﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾", "سورة الرعد • آية ٢٨"),
            DailyAyah("﴿ فَإِنَّ مَعَ الْعُسْرِ يُسْرًا ۝ إِنَّ مَعَ الْعُسْرِ يُسْرًا ﴾", "سورة الشرح • آية ٥-٦"),
            DailyAyah("﴿ وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ ﴾", "سورة الطلاق • آية ٣"),
            DailyAyah("﴿ لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا ﴾", "سورة البقرة • آية ٢٨٦"),
            DailyAyah("﴿ رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ ﴾", "سورة البقرة • آية ٢٠١"),
            DailyAyah("﴿ وَقُل رَّبِّ زِدْنِي عِلْمًا ﴾", "سورة طه • آية ١١٤"),
            DailyAyah("﴿ إِنَّ اللَّهَ مَعَ الصَّابِرِينَ ﴾", "سورة البقرة • آية ١٥٣"),
            DailyAyah("﴿ فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ ﴾", "سورة البقرة • آية ١٥٢"),
            DailyAyah("﴿ وَمَا تَوْفِيقِي إِلَّا بِاللَّهِ عَلَيْهِ تَوَكَّلْتُ وَإِلَيْهِ أُنِيبُ ﴾", "سورة هود • آية ٨٨"),
            DailyAyah("﴿ إِنَّ رَحْمَتَ اللَّهِ قَرِيبٌ مِّنَ الْمُحْسِنِينَ ﴾", "سورة الأعراف • آية ٥٦"),
            DailyAyah("﴿ وَاسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ ﴾", "سورة البقرة • آية ٤٥"),
            DailyAyah("﴿ رَبِّ اشْرَحْ لِي صَدْرِي ۝ وَيَسِّرْ لِي أَمْرِي ﴾", "سورة طه • آية ٢٥-٢٦"),
            DailyAyah("﴿ وَهُوَ مَعَكُمْ أَيْنَ مَا كُنتُمْ ﴾", "سورة الحديد • آية ٤"),
            DailyAyah("﴿ قُلْ يَا عِبَادِيَ الَّذِينَ أَسْرَفُوا عَلَىٰ أَنفُسِهِمْ لَا تَقْنَطُوا مِن رَّحْمَةِ اللَّهِ ﴾", "سورة الزمر • آية ٥٣"),
            DailyAyah("﴿ وَمَن يَتَّقِ اللَّهَ يَجْعَل لَّهُ مَخْرَجًا ۝ وَيَرْزُقْهُ مِنْ حَيْثُ لَا يَحْتَسِبُ ﴾", "سورة الطلاق • آية ٢-٣")
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val calendar = Calendar.getInstance()
        val dayOfYear = calendar.get(Calendar.DAY_OF_YEAR)
        val ayah = dailyAyahs[dayOfYear % dailyAyahs.size]
        val dateText = SimpleDateFormat("EEEE، d MMMM", Locale("ar")).format(calendar.time)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.ibrahim_home_widget).apply {
                setTextViewText(R.id.widget_date, dateText)
                setTextViewText(R.id.widget_ayah, ayah.text)
                setTextViewText(R.id.widget_surah, ayah.surah)
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
