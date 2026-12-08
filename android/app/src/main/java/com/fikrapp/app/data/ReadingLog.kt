package com.fikrapp.app.data

import android.content.Context
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/** Every day's reading, on the device only — a port of the iOS ReadingLog. */
class ReadingLog(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences("fikr", Context.MODE_PRIVATE)
    private val json = Json { ignoreUnknownKeys = true }

    var days: Map<String, ReadingDay>
        get() = prefs.getString("readingDays", null)?.let { runCatching { json.decodeFromString<Map<String, ReadingDay>>(it) }.getOrNull() } ?: emptyMap()
        set(v) = prefs.edit().putString("readingDays", json.encodeToString(v)).apply()

    var pauses: List<ExcusedPause>
        get() = prefs.getString("excusedPauses", null)?.let { runCatching { json.decodeFromString<List<ExcusedPause>>(it) }.getOrNull() } ?: emptyList()
        set(v) = prefs.edit().putString("excusedPauses", json.encodeToString(v)).apply()

    /** The day the "welcome back" card was dismissed for (so it shows once per break). */
    var welcomeBackSeen: String?
        get() = prefs.getString("welcomeBackSeen", null)
        set(v) = prefs.edit().putString("welcomeBackSeen", v).apply()

    /** One-time import of the days completed before the reading log existed. */
    fun migrate(completedDays: Set<String>) {
        if (prefs.getBoolean("readingLogMigrated", false)) return
        val all = days.toMutableMap()
        for (key in completedDays) if (key !in all) all[key] = ReadingDay(portions = 1, sources = setOf(ReadingSource.MIGRATED))
        days = all
        prefs.edit().putBoolean("readingLogMigrated", true).apply()
    }

    fun record(day: String, ayat: Int, seconds: Int, source: ReadingSource, countsAsPortion: Boolean = true,
               reflection: String? = null, journal: JournalEntry? = null) {
        val all = days.toMutableMap()
        val entry = all[day] ?: ReadingDay()
        all[day] = entry.copy(
            portions = entry.portions + if (countsAsPortion) 1 else 0,
            ayat = entry.ayat + ayat,
            seconds = entry.seconds + seconds,
            sources = entry.sources + source,
            reflections = if (!reflection.isNullOrEmpty()) entry.reflections + reflection else entry.reflections,
            journal = if (journal != null) entry.journal + journal else entry.journal,
        )
        days = all
    }

    /** Adds a journal entry without counting a reading (e.g. a finished challenge). */
    fun addJournal(entry: JournalEntry, day: String) {
        val all = days.toMutableMap()
        val value = all[day] ?: ReadingDay()
        all[day] = value.copy(journal = value.journal + entry)
        days = all
    }

    val journalEntries: List<JournalEntry> get() = days.values.flatMap { it.journal }.sortedByDescending { it.date }

    fun isRead(day: String): Boolean = (days[day]?.portions ?: 0) > 0

    // Excused pause

    fun activePause(today: String): ExcusedPause? {
        val last = pauses.lastOrNull() ?: return null
        if (last.end != null) return null
        // Past the cap: it has ended on its own.
        return if (StreakEngine.excusedRange(last.start, null, today).lastOrNull() == today) last else null
    }

    fun startPause(reason: ExcusedPause.Reason, today: String) {
        if (activePause(today) != null) return
        closeOpenPause(today)
        pauses = pauses + ExcusedPause(today, null, reason)
    }

    /** Ends the running pause; today counts again. */
    fun endPause(today: String) {
        val all = pauses.toMutableList()
        val last = all.lastOrNull() ?: return
        if (last.end != null) return
        val yesterday = DayMath.adding(-1, today)
        if (yesterday < last.start) all.removeAt(all.lastIndex) else all[all.lastIndex] = last.copy(end = yesterday)
        pauses = all
    }

    private fun closeOpenPause(today: String) {
        val all = pauses.toMutableList()
        val last = all.lastOrNull() ?: return
        if (last.end != null) return
        all[all.lastIndex] = last.copy(end = StreakEngine.excusedRange(last.start, null, today).lastOrNull() ?: last.start)
        pauses = all
    }

    fun excusedDays(today: String): Set<String> = pauses.flatMap { StreakEngine.excusedRange(it.start, it.end, today) }.toSet()

    fun streak(today: String = DayMath.today()): StreakEngine.State =
        StreakEngine.evaluate(days.mapValues { it.value.portions }, excusedDays(today), today)
}

/** An optional target on top of the streak; it never decides whether the day counts. */
enum class DailyGoal(val title: String, val detail: String, val ayat: Int?) {
    PORTION("One portion", "Today's ayah, about a minute", null),
    TEN_AYAT("10 ayat", "A few minutes", 10),
    PAGE("A page", "About 15 ayat, 5 minutes", 15),
    HALF_JUZ("Half a juz", "About 100 ayat, 20 minutes", 100),
    JUZ("A juz", "About 200 ayat, 40 minutes · a khatm a month", 200);

    fun progress(day: ReadingDay?): Double {
        day ?: return 0.0
        val target = ayat ?: return if (day.portions > 0) 1.0 else 0.0
        return minOf(1.0, day.ayat.toDouble() / target)
    }

    fun label(day: ReadingDay?): String {
        if (progress(day) >= 1) return "Goal met"
        val target = ayat ?: return "One portion"
        return "${day?.ayat ?: 0} of $target ayat"
    }
}
