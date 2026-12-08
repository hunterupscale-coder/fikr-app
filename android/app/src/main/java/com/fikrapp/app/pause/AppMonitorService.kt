package com.fikrapp.app.pause

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import com.fikrapp.app.FikrApplication
import com.fikrapp.app.MainActivity
import com.fikrapp.app.R
import com.fikrapp.app.data.DayKey
import com.fikrapp.app.data.FikrStore
import com.fikrapp.app.prayer.PrayerCalculator
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * Android has no Screen Time API, so Fikr watches which app is in front (Usage access) and, when
 * it's one the user chose and the pause rule says "paused", shows the pause screen over it
 * (Display over other apps). Runs as a low-priority foreground service; it only checks while the
 * screen is on, and nothing it sees leaves the phone.
 */
class AppMonitorService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private var loop: Job? = null
    private var foregroundPackage: String? = null
    private var lastPausedPackage: String? = null
    private var lastPausedAt = 0L
    private var windowsDay = ""

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ServiceCompat.startForeground(
            this, NOTIFICATION_ID, notification(),
            if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0,
        )
        if (loop?.isActive != true) loop = scope.launch { watch() }
        return START_STICKY
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private suspend fun watch() {
        val usage = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        val store = FikrStore(this)
        var lastQuery = System.currentTimeMillis() - 10_000

        while (scope.isActive) {
            val blocked = store.blockedPackages
            if (blocked.isEmpty() || !store.isOnboarded) {
                stopSelf()
                return
            }
            if (power.isInteractive) {
                val now = System.currentTimeMillis()
                foregroundPackage = latestForeground(usage, lastQuery, now) ?: foregroundPackage
                lastQuery = now - 1_000

                // Recompute prayer windows once a day (times shift a little every day).
                val today = DayKey.of(now)
                if (today != windowsDay) {
                    PrayerCalculator.refreshWindows(store, now)
                    windowsDay = today
                }

                val app = foregroundPackage
                if (app != null && app in blocked && app != packageName && !PauseActivity.isShowing) {
                    val state = PauseEngine.state(store, now)
                    val recentlyShown = app == lastPausedPackage && now - lastPausedAt < 1_500
                    if (state.isPaused && !recentlyShown) {
                        lastPausedPackage = app
                        lastPausedAt = now
                        store.recordEvent("Opened $app → ${state.summary}")
                        PauseActivity.show(this, app)
                    }
                }
                delay(700)
            } else {
                delay(2_000)
            }
        }
    }

    /** The package of the most recent app that came to the front between `from` and `to`. */
    private fun latestForeground(usage: UsageStatsManager, from: Long, to: Long): String? {
        val events = usage.queryEvents(from, to)
        val event = UsageEvents.Event()
        var latest: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (isResumed(event.eventType)) latest = event.packageName
        }
        return latest
    }

    @Suppress("DEPRECATION")
    private fun isResumed(type: Int): Boolean =
        if (Build.VERSION.SDK_INT >= 29) type == UsageEvents.Event.ACTIVITY_RESUMED
        else type == UsageEvents.Event.MOVE_TO_FOREGROUND

    private fun notification(): Notification {
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, FikrApplication.CHANNEL_MONITOR)
            .setSmallIcon(R.drawable.ic_stat_fikr)
            .setContentTitle("Fikr is on")
            .setContentText("Your chosen apps pause until you read today's ayah.")
            .setContentIntent(open)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    companion object {
        private const val NOTIFICATION_ID = 1001
    }
}

/** Restarts the monitor after the phone reboots or Fikr updates. */
class BootReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val model = (context.applicationContext as? FikrApplication)?.model ?: return
        model.ensureMonitor()
        model.rescheduleReminders()
    }
}
