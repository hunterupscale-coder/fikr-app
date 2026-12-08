package com.fikrapp.app.data

import kotlinx.serialization.Serializable
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/**
 * Calendar-day keys ("yyyy-MM-dd") and the arithmetic on them — a port of the iOS DayMath.
 * Keys are made in the phone's *current* time zone at the moment of the call; arithmetic uses
 * dates only, so daylight-saving changes never skip or repeat a day.
 */
object DayMath {
    fun key(millis: Long, zone: ZoneId = ZoneId.systemDefault()): String =
        Instant.ofEpochMilli(millis).atZone(zone).toLocalDate().toString()

    fun today(): String = key(System.currentTimeMillis())

    /** Start of the key's day in `zone`, in epoch millis. */
    fun startOfDay(key: String, zone: ZoneId = ZoneId.systemDefault()): Long? =
        runCatching { LocalDate.parse(key).atStartOfDay(zone).toInstant().toEpochMilli() }.getOrNull()

    fun adding(days: Int, key: String): String = runCatching { LocalDate.parse(key).plusDays(days.toLong()).toString() }.getOrDefault(key)

    /** Whole days from `a` to `b` (positive when `b` is later). */
    fun days(a: String, b: String): Int = runCatching { ChronoUnit.DAYS.between(LocalDate.parse(a), LocalDate.parse(b)).toInt() }.getOrDefault(0)

    fun month(key: String): String = key.take(7)
}

/**
 * The streak rules as a pure function of what was read — a direct port of the iOS StreakEngine,
 * covered by the same unit tests.
 * - A day counts once at least one portion was read.
 * - Two grace days to start with; a missed day uses one automatically. Every 7 days read gives one back, up to 2.
 * - Excused days (menses, illness, travel) are neutral.
 * - Make-up: with no grace day left, reading 2 portions the next day recovers a missed day.
 * - Lifetime days, best streak and this month never reset.
 */
object StreakEngine {
    const val MAX_GRACE_DAYS = 2
    const val DAYS_PER_GRACE_REFILL = 7
    const val MAX_EXCUSED_DAYS = 10
    const val MAKE_UP_PORTIONS = 2
    val MILESTONES = listOf(3, 7, 30, 40, 100, 365)

    data class State(
        val current: Int = 0,
        val best: Int = 0,
        val lifetime: Int = 0,
        val thisMonth: Int = 0,
        val graceLeft: Int = MAX_GRACE_DAYS,
        val graceDays: Set<String> = emptySet(),
        val madeUpDays: Set<String> = emptySet(),
        val isTodayRead: Boolean = false,
        val needsMakeUp: Boolean = false,
        val makeUpPortionsLeft: Int = 0,
        val lastBrokenStreak: Int = 0,
        val brokenOn: String? = null,
    )

    fun evaluate(portions: Map<String, Int>, excused: Set<String>, today: String): State {
        val readDays = portions.filter { it.value > 0 }.keys
        val lifetime = readDays.count { it <= today }
        val thisMonth = readDays.count { it <= today && DayMath.month(it) == DayMath.month(today) }
        val isTodayRead = (portions[today] ?: 0) > 0
        val first = readDays.minOrNull()
        if (first == null || first > today) return State(lifetime = lifetime, thisMonth = thisMonth, isTodayRead = isTodayRead)

        var grace = MAX_GRACE_DAYS
        var readSinceRefill = 0
        var run = 0
        var best = 0
        val graceDays = mutableSetOf<String>()
        val madeUpDays = mutableSetOf<String>()
        var needsMakeUp = false
        var makeUpLeft = 0
        var lastBroken = 0
        var brokenOn: String? = null
        val yesterday = DayMath.adding(-1, today)

        var day: String = first
        while (day <= today) {
            val read = portions[day] ?: 0
            when {
                read > 0 -> {
                    run += 1
                    best = maxOf(best, run)
                    readSinceRefill += 1
                    if (readSinceRefill >= DAYS_PER_GRACE_REFILL) {
                        readSinceRefill = 0
                        grace = minOf(MAX_GRACE_DAYS, grace + 1)
                    }
                }
                day in excused || day == today -> Unit   // neutral, or today still in progress
                run == 0 -> Unit                        // nothing to protect
                grace > 0 -> {
                    grace -= 1
                    graceDays += day
                }
                else -> {
                    val nextPortions = portions[DayMath.adding(1, day)] ?: 0
                    when {
                        nextPortions >= MAKE_UP_PORTIONS -> madeUpDays += day
                        day == yesterday -> {
                            needsMakeUp = true
                            makeUpLeft = MAKE_UP_PORTIONS - nextPortions
                        }
                        else -> {
                            lastBroken = run
                            brokenOn = day
                            run = 0
                            readSinceRefill = 0
                            grace = MAX_GRACE_DAYS   // a fresh start gets fresh grace days
                        }
                    }
                }
            }
            day = DayMath.adding(1, day)
        }
        return State(run, best, lifetime, thisMonth, grace, graceDays, madeUpDays, isTodayRead,
            needsMakeUp, makeUpLeft, lastBroken, brokenOn)
    }

    /** The milestone reached when a streak goes from `before` to `after` (null if none). */
    fun milestone(before: Int, after: Int): Int? =
        if (after <= before) null else MILESTONES.lastOrNull { it > before && it <= after }

    /**
     * Which day a reading finished at `now` counts for: until Fajr (or 4 am when Fajr is unknown)
     * a reading still counts for yesterday, if yesterday hasn't been read yet.
     */
    fun creditDay(now: Long, fajr: Long?, zone: ZoneId = ZoneId.systemDefault(), isRead: (String) -> Boolean): String {
        val today = DayMath.key(now, zone)
        val cutoff = if (fajr != null && DayMath.key(fajr, zone) == today) fajr
        else (DayMath.startOfDay(today, zone) ?: now) + 4 * 3_600_000L
        if (now >= cutoff) return today
        val yesterday = DayMath.adding(-1, today)
        return if (isRead(yesterday)) today else yesterday
    }

    /** Excused days of a pause from `start`, capped at MAX_EXCUSED_DAYS, up to `end` (inclusive) or today. */
    fun excusedRange(start: String, end: String?, today: String): List<String> {
        val last = listOf(end ?: today, today, DayMath.adding(MAX_EXCUSED_DAYS - 1, start)).min()
        if (start > last) return emptyList()
        val days = mutableListOf<String>()
        var day = start
        while (day <= last) {
            days += day
            day = DayMath.adding(1, day)
        }
        return days
    }
}

@Serializable
enum class ReadingSource { PORTION, SURAH, MIGRATED }

@Serializable
data class JournalEntry(
    val id: String = java.util.UUID.randomUUID().toString(),
    val date: Long,
    val reference: String,
    val question: String,
    val answer: String,
)

@Serializable
data class ReadingDay(
    val portions: Int = 0,
    val ayat: Int = 0,
    val seconds: Int = 0,
    val sources: Set<ReadingSource> = emptySet(),
    val reflections: List<String> = emptyList(),
    val journal: List<JournalEntry> = emptyList(),
)

@Serializable
data class ExcusedPause(val start: String, val end: String? = null, val reason: Reason) {
    @Serializable
    enum class Reason(val title: String) { MENSES("Menstruation"), ILLNESS("Illness"), TRAVEL("Travel"), OTHER("Something else") }
}
