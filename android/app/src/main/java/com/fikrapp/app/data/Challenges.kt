package com.fikrapp.app.data

import kotlinx.serialization.Serializable
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField

/**
 * Time-boxed reading challenges — a port of the iOS ChallengeEngine. A day counts when it's read,
 * or kept by the streak (grace, made-up or excused), so a challenge forgives what the streak forgives.
 */
@Serializable
enum class ChallengeKind(val length: Int, val title: String, val summary: String, val quote: String, val source: String) {
    FORTY(40, "40 days with the Quran", "Read every day for 40 days. Grace days and excused days still count.",
        "“The most beloved deeds to Allah are those done consistently, even if small.”", "Bukhari"),
    SHAWWAL(6, "Shawwal bridge", "Six days right after Eid, so Ramadan's reading doesn't stop with Ramadan.",
        "“The most beloved deeds to Allah are those done consistently, even if small.”", "Bukhari"),
    DHUL_HIJJAH(10, "The ten days of Dhul Hijjah", "The best days of the year: read on each of the first ten days of Dhul Hijjah.",
        "“There are no days in which righteous deeds are more beloved to Allah than these ten days.”", "Bukhari"),
    COMEBACK(7, "7-day return", "Seven days to settle back in. Small is fine.",
        "“The most beloved deeds to Allah are those done consistently, even if small.”", "Bukhari"),
}

@Serializable
data class ChallengeEnrollment(
    val id: String = java.util.UUID.randomUUID().toString(),
    val kind: ChallengeKind,
    /** First day of the window (for Dhul Hijjah, 1 Dhul Hijjah, which can be before the day they joined). */
    val start: String,
    val joinedOn: String,
    val finishedOn: String? = null,
    val completed: Boolean = false,
) {
    val end: String get() = DayMath.adding(kind.length - 1, start)
    val days: List<String> get() = (0 until kind.length).map { DayMath.adding(it, start) }
}

object ChallengeEngine {
    enum class DayState { READ, KEPT, MISSED, TODAY, UPCOMING }

    data class Progress(
        val days: List<DayState>,
        val counted: Int,
        val read: Int,
        val dayNumber: Int?,
        val isComplete: Boolean,
        val isBroken: Boolean,
        val isOver: Boolean,
    )

    fun progress(enrollment: ChallengeEnrollment, read: Set<String>, kept: Set<String>, today: String): Progress {
        val states = enrollment.days.map { day ->
            when {
                day in read -> DayState.READ
                day == today -> DayState.TODAY
                day > today -> DayState.UPCOMING
                day in kept -> DayState.KEPT
                else -> DayState.MISSED
            }
        }
        // Yesterday can still be saved today (a make-up reading), so only older misses end it.
        val yesterday = DayMath.adding(-1, today)
        val readCount = states.count { it == DayState.READ }
        val counted = readCount + states.count { it == DayState.KEPT }
        val index = DayMath.days(enrollment.start, today)
        return Progress(
            days = states,
            counted = counted,
            read = readCount,
            dayNumber = if (index in 0 until enrollment.kind.length) index + 1 else null,
            isComplete = counted == enrollment.kind.length,
            isBroken = enrollment.days.zip(states).any { (day, state) -> state == DayState.MISSED && day < yesterday },
            isOver = today > enrollment.end,
        )
    }

    // MARK: When challenges are offered

    data class HijriDay(val year: Int, val month: Int, val day: Int)

    /** Today's Hijri (Umm al-Qura) date, shifted by the user's moon-sighting adjustment. */
    fun hijri(dateKey: String, offset: Int): HijriDay? = runCatching {
        val h = HijrahDate.from(LocalDate.parse(dateKey).plusDays(offset.toLong()))
        HijriDay(h.get(ChronoField.YEAR), h.get(ChronoField.MONTH_OF_YEAR), h.get(ChronoField.DAY_OF_MONTH))
    }.getOrNull()

    /** The Gregorian day key of a Hijri date, undoing the user's adjustment. */
    fun dayKey(hijri: HijriDay, offset: Int): String? = runCatching {
        LocalDate.from(HijrahDate.of(hijri.year, hijri.month, hijri.day)).minusDays(offset.toLong()).toString()
    }.getOrNull()

    /** The window a challenge would cover if joined today, or null when it isn't on offer. */
    fun offer(kind: ChallengeKind, today: String, offset: Int): String? = when (kind) {
        ChallengeKind.FORTY, ChallengeKind.COMEBACK -> today
        ChallengeKind.SHAWWAL -> {
            // From Eid to the 24th, so all six days still fit in Shawwal.
            val h = hijri(today, offset)
            if (h != null && h.month == 10 && h.day <= 24) today else null
        }
        ChallengeKind.DHUL_HIJJAH -> {
            // From ten days before until the 9th, starting on 1 Dhul Hijjah.
            val h = hijri(today, offset)
            when {
                h == null -> null
                (h.month == 12 && h.day <= 9) || (h.month == 11 && h.day >= 20) -> dayKey(HijriDay(h.year, 12, 1), offset)
                else -> null
            }
        }
    }

    // MARK: Kahf Fridays

    const val KAHF_AYAT_NEEDED = 100

    /** Fridays in a row with Al-Kahf read; this Friday, if not done yet, doesn't break the run. */
    fun kahfRun(done: Set<String>, today: String): Int {
        val date = runCatching { LocalDate.parse(today) }.getOrNull() ?: return 0
        val back = (date.dayOfWeek.value - DayOfWeek.FRIDAY.value + 7) % 7
        var friday = DayMath.adding(-back, today)
        if (friday !in done && friday == today) friday = DayMath.adding(-7, friday)
        var run = 0
        while (friday in done) {
            run++
            friday = DayMath.adding(-7, friday)
        }
        return run
    }

    fun isFriday(today: String, zone: ZoneId = ZoneId.systemDefault()): Boolean =
        runCatching { LocalDate.parse(today).dayOfWeek == DayOfWeek.FRIDAY }.getOrDefault(false)
}
