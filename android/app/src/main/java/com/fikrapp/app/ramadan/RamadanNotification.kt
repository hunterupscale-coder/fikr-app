package com.fikrapp.app.ramadan

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.fikrapp.app.FikrModel
import com.fikrapp.app.MainActivity
import com.fikrapp.app.R
import com.fikrapp.app.data.Salah
import com.fikrapp.app.prayer.PrayerCalculator

/**
 * Android's take on the iOS Ramadan Live Activity: a quiet, ongoing notification with a live
 * countdown to iftar (or to the end of suhoor), and the Ramadan khatm's juz. Shown only while
 * Ramadan mode is on and a location is set; it removes itself when the countdown ends.
 */
object RamadanNotification {
    const val CHANNEL = "ramadan"
    private const val ID = 2001

    fun update(context: Context, model: FikrModel) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val settings = model.prayerSettings
        if (!model.isRamadanModeActive || !settings.hasLocation || !NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            manager.cancel(ID)
            return
        }
        val now = System.currentTimeMillis()
        val today = PrayerCalculator.times(now, settings)
        val fajr = today.firstOrNull { it.salah == Salah.FAJR }?.time
        val maghrib = today.firstOrNull { it.salah == Salah.MAGHRIB }?.time
        if (fajr == null || maghrib == null) { manager.cancel(ID); return }
        val (label, time) = when {
            now < fajr -> "Suhoor ends" to fajr
            now < maghrib -> "Iftar" to maghrib
            else -> "Suhoor ends" to (PrayerCalculator.times(now + 86_400_000L, settings).firstOrNull { it.salah == Salah.FAJR }?.time ?: run {
                manager.cancel(ID); return
            })
        }
        val day = model.ramadanStatus.day
        val title = buildString {
            append(label)
            append(" · ")
            append(java.text.DateFormat.getTimeInstance(java.text.DateFormat.SHORT).format(java.util.Date(time)))
        }
        val text = buildString {
            append(day?.let { "Ramadan day $it" } ?: "Ramadan")
            if (model.isRamadanKhatmActive) append(" · Juz ${model.currentJuz} of 30")
        }
        val open = PendingIntent.getActivity(
            context, 3, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_fikr)
            .setContentTitle(title)
            .setContentText(text)
            .setWhen(time)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setTimeoutAfter((time - now).coerceAtLeast(1_000L))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(open)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .build()
        runCatching { manager.notify(ID, notification) }
    }
}
