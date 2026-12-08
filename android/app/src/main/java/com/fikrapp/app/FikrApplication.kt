package com.fikrapp.app

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import com.fikrapp.app.store.StoreManager
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob

class FikrApplication : Application() {
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    lateinit var model: FikrModel
        private set
    lateinit var storeManager: StoreManager
        private set

    override fun onCreate() {
        super.onCreate()
        createChannels()
        model = FikrModel(this, scope)
        storeManager = StoreManager(this, scope) { hasPlus -> model.setPlus(hasPlus) }
    }

    private fun createChannels() {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_MONITOR, "Pausing your apps", NotificationManager.IMPORTANCE_MIN).apply {
                description = "Shown while Fikr watches for the apps you chose to pause."
                setShowBadge(false)
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(com.fikrapp.app.reminders.ReminderScheduler.CHANNEL, "Daily reminders", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "A gentle reminder for today's reading, and Al-Kahf on Fridays."
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(com.fikrapp.app.ramadan.RamadanNotification.CHANNEL, "Ramadan", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Today's iftar or suhoor time and your Ramadan khatm, while Ramadan mode is on."
                setShowBadge(false)
            }
        )
    }

    companion object {
        const val CHANNEL_MONITOR = "monitor"
    }
}

val android.content.Context.fikr: FikrApplication get() = applicationContext as FikrApplication
