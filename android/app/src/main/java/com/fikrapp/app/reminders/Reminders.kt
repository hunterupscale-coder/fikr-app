package com.fikrapp.app.reminders

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.fikrapp.app.FikrApplication
import com.fikrapp.app.MainActivity
import com.fikrapp.app.R
import com.fikrapp.app.data.DayMath
import com.fikrapp.app.data.PrayerSettings
import com.fikrapp.app.data.ReadingLog
import com.fikrapp.app.data.Salah
import com.fikrapp.app.prayer.PrayerCalculator
import kotlinx.serialization.Serializable
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId

/** When the daily reminder comes — the same settings as iOS. */
@Serializable
data class ReminderSettings(
    val isEnabled: Boolean = false,
    val anchor: Anchor = Anchor.AFTER_FAJR,
    val hour: Int = 8,
    val minute: Int = 0,
    /** A second reminder in the evening, only on days not yet read. */
    val streakSaver: Boolean = true,
    /** Friday morning: Surah Al-Kahf. */
    val kahfFriday: Boolean = true,
) {
    @Serializable
    enum class Anchor(val title: String) { AFTER_FAJR("After Fajr"), AFTER_ISHA("After Isha"), CUSTOM("At a time I choose") }
}

/**
 * Schedules local reminders for the next week: at most two a day (the anchor and the evening
 * streak saver), never on a day already read, and with gentle copy that rotates.
 * Rescheduled whenever the app opens, after every reading, on boot, and when settings change.
 * The receiver checks again when an alarm fires, so a reading in between always wins.
 */
object ReminderScheduler {
    const val DAYS_AHEAD = 7
    const val SAVER_HOUR = 21
    const val KAHF_HOUR = 10
    const val CHANNEL = "reminders"

    enum class Kind { ANCHOR, SAVER, KAHF }

    data class Context(
        val settings: ReminderSettings,
        val prayerSettings: PrayerSettings,
        val isTodayRead: Boolean,
        val streak: Int,
        val todayReference: String,
        val isKahfDoneToday: Boolean,
    )

    data class Reminder(val kind: Kind, val dayOffset: Int, val day: String, val at: Long, val title: String, val body: String)

    /** The reminders to schedule (kept apart from the scheduling, so it's easy to reason about). */
    fun reminders(ctx: Context, now: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): List<Reminder> {
        if (!ctx.settings.isEnabled) return emptyList()
        val result = mutableListOf<Reminder>()
        val todayDate = java.time.Instant.ofEpochMilli(now).atZone(zone).toLocalDate()
        for (offset in 0 until DAYS_AHEAD) {
            val date = todayDate.plusDays(offset.toLong())
            val day = date.toString()
            val isToday = offset == 0
            val index = date.toEpochDay().toInt()
            fun at(hour: Int, minute: Int) = date.atTime(hour, minute).atZone(zone).toInstant().toEpochMilli()

            // Friday morning: Al-Kahf (even when today's ayah is already read).
            if (ctx.settings.kahfFriday && date.dayOfWeek == DayOfWeek.FRIDAY && !(isToday && ctx.isKahfDoneToday)) {
                val time = at(KAHF_HOUR, 0)
                if (time > now) result += Reminder(Kind.KAHF, offset, day, time, "It's Friday: Surah Al-Kahf", KAHF_LINE)
            }
            if (isToday && ctx.isTodayRead) continue
            val anchor = anchorTime(date, ctx, zone)
            if (anchor > now) {
                val line = ANCHOR_LINES[Math.floorMod(index, ANCHOR_LINES.size)]
                result += Reminder(Kind.ANCHOR, offset, day, anchor, "Your minute with the Quran",
                    if (isToday) "$line · ${ctx.todayReference}" else line)
            }
            if (ctx.settings.streakSaver) {
                val saver = at(SAVER_HOUR, 0)
                // Skip when the anchor itself is in the evening: two reminders that close would nag.
                if (saver > now && saver - anchor >= 90 * 60_000L) {
                    val title = if (isToday && ctx.streak > 0) "Day ${ctx.streak + 1} is waiting" else "Before the day ends"
                    result += Reminder(Kind.SAVER, offset, day, saver, title, SAVER_LINES[Math.floorMod(index, SAVER_LINES.size)])
                }
            }
        }
        return result
    }

    fun anchorTime(date: LocalDate, ctx: Context, zone: ZoneId = ZoneId.systemDefault()): Long {
        val noon = date.atTime(12, 0).atZone(zone).toInstant().toEpochMilli()
        val prayers = PrayerCalculator.times(noon, ctx.prayerSettings)
        fun at(hour: Int, minute: Int) = date.atTime(hour, minute).atZone(zone).toInstant().toEpochMilli()
        return when (ctx.settings.anchor) {
            ReminderSettings.Anchor.AFTER_FAJR -> prayers.firstOrNull { it.salah == Salah.FAJR }?.let { it.time + 20 * 60_000L } ?: at(6, 30)
            ReminderSettings.Anchor.AFTER_ISHA -> prayers.firstOrNull { it.salah == Salah.ISHA }?.let { it.time + 30 * 60_000L } ?: at(21, 0)
            ReminderSettings.Anchor.CUSTOM -> at(ctx.settings.hour, ctx.settings.minute)
        }
    }

    /** Replaces every pending reminder with the next week's. */
    fun reschedule(context: android.content.Context, ctx: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        // Cancel every slot, then set the ones that apply.
        for (offset in 0 until DAYS_AHEAD) for (kind in Kind.entries) {
            pending(context, kind, offset, null, PendingIntent.FLAG_NO_CREATE)?.let { alarms.cancel(it); it.cancel() }
        }
        for (r in reminders(ctx)) {
            val intent = pending(context, r.kind, r.dayOffset, r, PendingIntent.FLAG_UPDATE_CURRENT) ?: continue
            // Inexact is fine for a gentle reminder, and needs no special alarm permission.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, r.at, intent)
        }
    }

    private fun pending(context: android.content.Context, kind: Kind, offset: Int, r: Reminder?, flags: Int): PendingIntent? {
        val intent = Intent(context, ReminderReceiver::class.java).setAction("com.fikrapp.app.REMINDER.${kind.name}.$offset")
        if (r != null) {
            intent.putExtra("kind", r.kind.name).putExtra("day", r.day).putExtra("title", r.title).putExtra("body", r.body)
        }
        return PendingIntent.getBroadcast(context, kind.ordinal * 100 + offset, intent, flags or PendingIntent.FLAG_IMMUTABLE)
    }

    const val KAHF_LINE = "Whoever reads Al-Kahf on Friday, light shines for them between the two Fridays. · al-Hakim"

    // Gentle copy only: no guilt, nothing about Allah being disappointed.
    val ANCHOR_LINES = listOf(
        "One ayah before the scroll",
        "A quiet minute for your heart",
        "Today's ayah is ready for you",
        "Start with the words that matter most",
        "A little, every day, is beloved",
        "Your daily ayah is waiting, whenever you're ready",
        "Pause. Read. Breathe",
        "Make the first thing you read today the Quran",
        "A minute with the Quran, then the rest of your day",
        "Small and steady: today's reading",
        "Hearts find rest in the remembrance of Allah",
        "Read, and let one ayah stay with you today",
        "Your reading is ready, about a minute",
        "Before the feed, a few ayat",
        "Come back to the Quran for a moment",
    )

    val SAVER_LINES = listOf(
        "One ayah keeps your streak going.",
        "There's still time for today's reading.",
        "A minute before bed is enough.",
        "End the day with a few ayat.",
        "Your streak is safe with one short reading.",
        "Close the day with the Quran.",
        "Just one portion, whenever you're ready.",
        "A few ayat before you sleep.",
        "Today isn't over yet. A minute is enough.",
        "Small deeds done consistently are beloved. One ayah tonight?",
        "Your daily reading is still waiting.",
        "Wind down with today's ayah.",
        "Keep today in your streak with one short reading.",
        "A calm minute with the Quran before sleep.",
        "Finish today with something that lasts.",
    )
}

/** Posts a reminder when its alarm fires — unless the day was read in the meantime. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val kind = intent.getStringExtra("kind")?.let { runCatching { ReminderScheduler.Kind.valueOf(it) }.getOrNull() } ?: return
        val day = intent.getStringExtra("day") ?: return
        if (day != DayMath.today()) return
        val app = context.applicationContext as? FikrApplication
        when (kind) {
            ReminderScheduler.Kind.KAHF -> if (app?.model?.isKahfDoneToday == true) return
            else -> if (ReadingLog(context).isRead(day)) return
        }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return

        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .apply {
                if (kind == ReminderScheduler.Kind.KAHF) putExtra(MainActivity.EXTRA_OPEN_SURAH, 18)
                else putExtra(MainActivity.EXTRA_OPEN_READER, true)
            }
        val tap = PendingIntent.getActivity(context, kind.ordinal, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(context, ReminderScheduler.CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_fikr)
            .setContentTitle(intent.getStringExtra("title"))
            .setContentText(intent.getStringExtra("body"))
            .setStyle(NotificationCompat.BigTextStyle().bigText(intent.getStringExtra("body")))
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        runCatching { context.getSystemService(NotificationManager::class.java).notify(1000 + kind.ordinal, notification) }
    }

    companion object {
        /** Removes today's posted reminders once today is read. */
        fun clearToday(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            manager.cancel(1000 + ReminderScheduler.Kind.ANCHOR.ordinal)
            manager.cancel(1000 + ReminderScheduler.Kind.SAVER.ordinal)
        }
    }
}
