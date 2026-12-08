package com.fikrapp.app.data

import android.content.Context
import android.content.SharedPreferences
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** yyyy-MM-dd keys for days, in the phone's time zone. */
object DayKey {
    private fun format() = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    fun of(timeMillis: Long = System.currentTimeMillis()): String = format().format(Date(timeMillis))
    fun today(): String = of()
}

/**
 * All settings, stored on the device only (SharedPreferences). Read by the app, the background
 * monitor service, the pause screen and the widget — the Android equivalent of the iOS App Group.
 */
class FikrStore(context: Context) {
    private val prefs: SharedPreferences = context.applicationContext.getSharedPreferences("fikr", Context.MODE_PRIVATE)
    private val json = Json { ignoreUnknownKeys = true }

    // Onboarding & profile
    var isOnboarded: Boolean
        get() = prefs.getBoolean("isOnboarded", false)
        set(v) = prefs.edit().putBoolean("isOnboarded", v).apply()
    var intentions: Set<String>
        get() = prefs.getStringSet("intentions", setOf("Scroll less")) ?: emptySet()
        set(v) = prefs.edit().putStringSet("intentions", v).apply()
    var hardestApp: String
        get() = prefs.getString("hardestApp", "Instagram") ?: "Instagram"
        set(v) = prefs.edit().putString("hardestApp", v).apply()
    var dailyHours: Int
        get() = prefs.getInt("dailyHours", 4)
        set(v) = prefs.edit().putInt("dailyHours", v).apply()

    // Pausing
    var mode: GateMode
        get() = runCatching { GateMode.valueOf(prefs.getString("mode", "GENTLE")!!) }.getOrDefault(GateMode.GENTLE)
        set(v) = prefs.edit().putString("mode", v.name).apply()
    /** Package names of the apps the user chose to pause. */
    var blockedPackages: Set<String>
        get() = prefs.getStringSet("blockedPackages", emptySet()) ?: emptySet()
        set(v) = prefs.edit().putStringSet("blockedPackages", v).apply()
    /** Minutes apps open after reading (Gentle); RESTOFDAY = until midnight. */
    var unlockMinutes: Int
        get() = prefs.getInt("unlockMinutes", 30)
        set(v) = prefs.edit().putInt("unlockMinutes", if (v == REST_OF_DAY) REST_OF_DAY else v.coerceAtLeast(15)).apply()
    var unlockUntil: Long
        get() = prefs.getLong("unlockUntil", 0L)
        set(v) = prefs.edit().putLong("unlockUntil", v).apply()

    fun unlockEnd(now: Long, minutes: Int): Long =
        if (minutes == REST_OF_DAY) {
            Calendar.getInstance().apply { timeInMillis = now; set(Calendar.HOUR_OF_DAY, 23); set(Calendar.MINUTE, 59); set(Calendar.SECOND, 0) }.timeInMillis
        } else now + minutes * 60_000L

    // Reading
    var completedDays: Set<String>
        get() = prefs.getStringSet("completedDays", emptySet()) ?: emptySet()
        set(v) = prefs.edit().putStringSet("completedDays", v).apply()
    val isTodayCompleted: Boolean get() = DayKey.today() in completedDays
    fun markTodayCompleted() { completedDays = completedDays + DayKey.today() }

    var readingPlan: ReadingPlan
        get() = runCatching { ReadingPlan.valueOf(prefs.getString("readingPlan", "DAILY")!!) }.getOrDefault(ReadingPlan.DAILY)
        set(v) = prefs.edit().putString("readingPlan", v.name).apply()
    var ayatPerSession: Int
        get() = prefs.getInt("ayatPerSession", 5)
        set(v) = prefs.edit().putInt("ayatPerSession", v).apply()
    var khatmPosition: QuranPosition
        get() = prefs.getString("khatmPosition", null)?.let { runCatching { json.decodeFromString<QuranPosition>(it) }.getOrNull() } ?: QuranPosition.START
        set(v) = prefs.edit().putString("khatmPosition", json.encodeToString(v)).apply()
    var khatmsCompleted: Int
        get() = prefs.getInt("khatmsCompleted", 0)
        set(v) = prefs.edit().putInt("khatmsCompleted", v).apply()
    var currentInsightId: String?
        get() = prefs.getString("currentInsightId", null)
        set(v) = prefs.edit().putString("currentInsightId", v).apply()
    var recentInsightIds: List<String>
        get() = prefs.getString("recentInsightIds", "")!!.split(",").filter { it.isNotEmpty() }
        set(v) = prefs.edit().putString("recentInsightIds", v.takeLast(15).joinToString(",")).apply()
    var translationCode: String?
        get() = prefs.getString("translationCode", null)
        set(v) = prefs.edit().putString("translationCode", v).apply()
    var todayReference: String
        get() = prefs.getString("todayReference", "Today's ayah") ?: "Today's ayah"
        set(v) = prefs.edit().putString("todayReference", v).apply()

    // Ramadan
    var ramadanSetting: RamadanModeSetting
        get() = runCatching { RamadanModeSetting.valueOf(prefs.getString("ramadanSetting", "AUTOMATIC")!!) }.getOrDefault(RamadanModeSetting.AUTOMATIC)
        set(v) = prefs.edit().putString("ramadanSetting", v.name).apply()
    var hijriOffset: Int
        get() = prefs.getInt("hijriOffset", 0)
        set(v) = prefs.edit().putInt("hijriOffset", v).apply()
    var ramadanKhatm: Boolean
        get() = prefs.getBoolean("ramadanKhatm", true)
        set(v) = prefs.edit().putBoolean("ramadanKhatm", v).apply()
    var ramadanAyatPerSession: Int
        get() = prefs.getInt("ramadanAyatPerSession", 10)
        set(v) = prefs.edit().putInt("ramadanAyatPerSession", v).apply()

    // Prayer
    var prayerSettings: PrayerSettings
        get() = prefs.getString("prayerSettings", null)?.let { runCatching { json.decodeFromString<PrayerSettings>(it) }.getOrNull() } ?: PrayerSettings()
        set(v) = prefs.edit().putString("prayerSettings", json.encodeToString(v)).apply()
    var prayerWindows: List<PrayerWindow>
        get() = prefs.getString("prayerWindows", null)?.let { runCatching { json.decodeFromString<List<PrayerWindow>>(it) }.getOrNull() } ?: emptyList()
        set(v) = prefs.edit().putString("prayerWindows", json.encodeToString(v)).apply()

    fun activePrayerWindow(now: Long = System.currentTimeMillis()): PrayerWindow? {
        if (!prayerSettings.isEnabled) return null
        return prayerWindows.firstOrNull { now >= it.start && now < it.end && !hasPrayed(it) }
    }

    fun markPrayed(window: PrayerWindow) {
        val keepFrom = DayKey.of(System.currentTimeMillis() - 36 * 3_600_000L)
        val marks = (prefs.getStringSet("prayedMarks", emptySet()) ?: emptySet()).filter { it >= keepFrom }.toMutableSet()
        marks.add("${window.dayKey}|${window.salah.name}")
        prefs.edit().putStringSet("prayedMarks", marks).apply()
    }

    fun hasPrayed(window: PrayerWindow): Boolean =
        "${window.dayKey}|${window.salah.name}" in (prefs.getStringSet("prayedMarks", emptySet()) ?: emptySet())

    // Audio, Plus, widget
    var reciterId: Int
        get() = prefs.getInt("reciterId", 7)
        set(v) = prefs.edit().putInt("reciterId", v).apply()
    var hasPlus: Boolean
        get() = prefs.getBoolean("hasPlus", false)
        set(v) = prefs.edit().putBoolean("hasPlus", v).apply()
    var debugPretendPlus: Boolean
        get() = prefs.getBoolean("debugPretendPlus", false)
        set(v) = prefs.edit().putBoolean("debugPretendPlus", v).apply()
    var widgetSnapshot: WidgetSnapshot?
        get() = prefs.getString("widgetSnapshot", null)?.let { runCatching { json.decodeFromString<WidgetSnapshot>(it) }.getOrNull() }
        set(v) = prefs.edit().putString("widgetSnapshot", v?.let { json.encodeToString(it) }).apply()

    // Daily loop, goal, bookmarks, challenges (ports of the iOS phases 1–5)
    var dailyAyahDay: String?
        get() = prefs.getString("dailyAyahDay", null)
        set(v) = prefs.edit().putString("dailyAyahDay", v).apply()
    var extraInsightId: String?
        get() = prefs.getString("extraInsightId", null)
        set(v) = prefs.edit().putString("extraInsightId", v).apply()
    var reminderSettings: com.fikrapp.app.reminders.ReminderSettings
        get() = prefs.getString("reminderSettings", null)?.let { runCatching { json.decodeFromString<com.fikrapp.app.reminders.ReminderSettings>(it) }.getOrNull() }
            ?: com.fikrapp.app.reminders.ReminderSettings()
        set(v) = prefs.edit().putString("reminderSettings", json.encodeToString(v)).apply()

    var dailyGoal: DailyGoal
        get() = runCatching { DailyGoal.valueOf(prefs.getString("dailyGoal", "PORTION")!!) }.getOrDefault(DailyGoal.PORTION)
        set(v) = prefs.edit().putString("dailyGoal", v.name).apply()
    var bookmarks: List<QuranPosition>
        get() = prefs.getString("bookmarks", null)?.let { runCatching { json.decodeFromString<List<QuranPosition>>(it) }.getOrNull() } ?: emptyList()
        set(v) = prefs.edit().putString("bookmarks", json.encodeToString(v)).apply()
    var lastSurahPosition: QuranPosition?
        get() = prefs.getString("lastSurahPosition", null)?.let { runCatching { json.decodeFromString<QuranPosition>(it) }.getOrNull() }
        set(v) = prefs.edit().putString("lastSurahPosition", v?.let { json.encodeToString(it) }).apply()
    var challenges: List<ChallengeEnrollment>
        get() = prefs.getString("challenges", null)?.let { runCatching { json.decodeFromString<List<ChallengeEnrollment>>(it) }.getOrNull() } ?: emptyList()
        set(v) = prefs.edit().putString("challenges", json.encodeToString(v)).apply()
    var kahfFridays: Set<String>
        get() = prefs.getStringSet("kahfFridays", emptySet()) ?: emptySet()
        set(v) = prefs.edit().putStringSet("kahfFridays", v).apply()
    var kahfAyat: Map<String, List<Int>>
        get() = prefs.getString("kahfAyat", null)?.let { runCatching { json.decodeFromString<Map<String, List<Int>>>(it) }.getOrNull() } ?: emptyMap()
        set(v) = prefs.edit().putString("kahfAyat", json.encodeToString(v)).apply()
    /** The support card on Home stays hidden until this time after "Not now". */
    var supportHiddenUntil: Long
        get() = prefs.getLong("supportHiddenUntil", 0L)
        set(v) = prefs.edit().putLong("supportHiddenUntil", v).apply()

    /** What the streak widget and pause screen show. */
    fun recordStreakForWidget(current: Int, isTodayRead: Boolean, readDays: List<String>) {
        prefs.edit().putInt("streakCurrent", current).putBoolean("streakTodayRead", isTodayRead)
            .putStringSet("streakReadDays", readDays.toSet()).apply()
    }
    val streakCurrent: Int get() = prefs.getInt("streakCurrent", 0)
    val streakTodayRead: Boolean get() = prefs.getBoolean("streakTodayRead", false)
    val streakReadDays: Set<String> get() = prefs.getStringSet("streakReadDays", emptySet()) ?: emptySet()

    // Diagnostics
    val pauseEvents: List<String> get() = prefs.getString("pauseEvents", "")!!.split("\n").filter { it.isNotEmpty() }
    fun recordEvent(text: String) {
        val line = "${SimpleDateFormat("d MMM HH:mm:ss", Locale.getDefault()).format(Date())}  $text"
        prefs.edit().putString("pauseEvents", (listOf(line) + pauseEvents).take(30).joinToString("\n")).apply()
    }

    companion object {
        const val REST_OF_DAY = -1
        fun unlockLabel(minutes: Int): String = when (minutes) {
            REST_OF_DAY -> "rest of today"
            60 -> "1 hour"
            120 -> "2 hours"
            else -> "$minutes min"
        }
    }
}
