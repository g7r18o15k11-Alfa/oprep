package com.alfaacademy.oprep

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar

/**
 * रोज़ की पढ़ाई की याद (25 दिसं 2026): तय समय पर एक सूचना, पूरी तरह फ़ोन में (इंटरनेट/सर्वर नहीं)।
 * AlarmManager.setAndAllowWhileIdle — Doze में भी बजे, और "exact alarm" की अलग अनुमति नहीं चाहिए (कुछ मिनट आगे-पीछे चलेगा)।
 * फ़ोन दोबारा चालू होने पर अलार्म मिट जाते हैं, इसलिए BOOT_COMPLETED पर फिर लगता है।
 */
object StudyReminder {
    const val ACTION = "com.alfaacademy.oprep.STUDY_REMINDER"
    private const val PREFS = "oprep_study_reminder"
    private const val CHANNEL = "oprep_study"
    private const val REQ = 7301
    private const val TAG = "study_reminder"

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Dart से: समय, पाठ, और आज की पढ़ाई हो चुकी हो तो [skipToday] */
    fun set(c: Context, hour: Int, minute: Int, title: String, body: String, skipToday: Boolean) {
        prefs(c).edit().putBoolean("on", true).putInt("h", hour).putInt("m", minute)
            .putString("title", title).putString("body", body).apply()
        schedule(c, skipToday)
    }

    fun cancel(c: Context) {
        prefs(c).edit().putBoolean("on", false).apply()
        (c.getSystemService(Context.ALARM_SERVICE) as? AlarmManager)?.cancel(pending(c))
    }

    private fun pending(c: Context): PendingIntent = PendingIntent.getBroadcast(
        c, REQ, Intent(c, StudyReminderReceiver::class.java).setAction(ACTION),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun schedule(c: Context, skipToday: Boolean = false) {
        val p = prefs(c)
        if (!p.getBoolean("on", false)) return
        val am = c.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val at = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, p.getInt("h", 19))
            set(Calendar.MINUTE, p.getInt("m", 0))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (skipToday || timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.timeInMillis, pending(c))
    }

    fun show(c: Context) {
        // ऐप सामने खुला है = छात्र पढ़ ही रहा है
        if (MainActivity.foreground) return
        if (Build.VERSION.SDK_INT >= 33 &&
            c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (!nm.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "पढ़ाई की याद / Study reminder", NotificationManager.IMPORTANCE_DEFAULT))
        }
        val p = prefs(c)
        val body = p.getString("body", "") ?: ""
        val open = PendingIntent.getActivity(c, REQ, Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL) else Notification.Builder(c)
        nm.notify(TAG, 0, b.setSmallIcon(R.drawable.ic_stat_oprep).setContentTitle(p.getString("title", "OPrep") ?: "OPrep").setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body)).setAutoCancel(true).setContentIntent(open).build())
    }
}

/** अलार्म (अपना ACTION) → सूचना + कल का अलार्म; फ़ोन चालू / ऐप अपडेट → केवल अलार्म फिर लगाना */
class StudyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            StudyReminder.ACTION -> {
                StudyReminder.show(context)
                StudyReminder.schedule(context)
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> StudyReminder.schedule(context)
        }
    }
}
