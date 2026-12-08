package com.fikrapp.app.data

import com.fikrapp.app.data.ChallengeEngine.DayState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Port of ios/FikrTests/ChallengeEngineTests.swift. */
class ChallengeEngineTest {
    private fun enrollment(kind: ChallengeKind, start: String = "2026-03-01") = ChallengeEnrollment(kind = kind, start = start, joinedOn = start)
    private fun days(offsets: List<Int>, start: String = "2026-03-01") = offsets.map { DayMath.adding(it, start) }.toSet()

    @Test fun progressMidway() {
        val p = ChallengeEngine.progress(enrollment(ChallengeKind.SHAWWAL), days(listOf(0, 1, 2)), emptySet(), "2026-03-04")
        assertEquals(listOf(DayState.READ, DayState.READ, DayState.READ, DayState.TODAY, DayState.UPCOMING, DayState.UPCOMING), p.days)
        assertEquals(3, p.counted); assertEquals(4, p.dayNumber)
        assertFalse(p.isComplete); assertFalse(p.isBroken); assertFalse(p.isOver)
    }

    @Test fun keptDaysCount() {
        val p = ChallengeEngine.progress(enrollment(ChallengeKind.SHAWWAL), days(listOf(0, 1, 3, 4, 5)), days(listOf(2)), "2026-03-06")
        assertEquals(6, p.counted); assertEquals(5, p.read); assertTrue(p.isComplete)
    }

    @Test fun missedDayBreaks() {
        val p = ChallengeEngine.progress(enrollment(ChallengeKind.SHAWWAL), days(listOf(0, 2, 3)), emptySet(), "2026-03-04")
        assertTrue(p.isBroken); assertFalse(p.isComplete)
    }

    @Test fun yesterdayMissedCanStillBeSaved() {
        val p = ChallengeEngine.progress(enrollment(ChallengeKind.SHAWWAL), days(listOf(0, 1)), emptySet(), "2026-03-04")
        assertEquals(DayState.MISSED, p.days[2]); assertFalse(p.isBroken)
    }

    @Test fun overAfterWindow() {
        val p = ChallengeEngine.progress(enrollment(ChallengeKind.SHAWWAL), days(listOf(0, 1)), emptySet(), "2026-03-20")
        assertTrue(p.isOver); assertNull(p.dayNumber); assertEquals(2, p.read)
    }

    @Test fun comebackIsSevenDaysFromToday() {
        assertEquals("2026-03-07", enrollment(ChallengeKind.COMEBACK).end)
        assertEquals("2026-05-02", ChallengeEngine.offer(ChallengeKind.COMEBACK, "2026-05-02", 0))
    }

    @Test fun fortyLength() {
        assertEquals("2026-04-09", enrollment(ChallengeKind.FORTY).end)
    }

    @Test fun shawwalOfferedAfterEidOnly() {
        val eid = ChallengeEngine.dayKey(ChallengeEngine.HijriDay(1448, 10, 1), 0)!!
        assertEquals(eid, ChallengeEngine.offer(ChallengeKind.SHAWWAL, eid, 0))
        assertNull(ChallengeEngine.offer(ChallengeKind.SHAWWAL, DayMath.adding(-2, eid), 0))
        assertNull(ChallengeEngine.offer(ChallengeKind.SHAWWAL, DayMath.adding(26, eid), 0))
    }

    @Test fun dhulHijjahStartsOnTheFirst() {
        val first = ChallengeEngine.dayKey(ChallengeEngine.HijriDay(1448, 12, 1), 0)!!
        assertEquals(first, ChallengeEngine.offer(ChallengeKind.DHUL_HIJJAH, DayMath.adding(-5, first), 0))
        assertEquals(first, ChallengeEngine.offer(ChallengeKind.DHUL_HIJJAH, DayMath.adding(4, first), 0))
        assertNull(ChallengeEngine.offer(ChallengeKind.DHUL_HIJJAH, DayMath.adding(9, first), 0))
        assertNull(ChallengeEngine.offer(ChallengeKind.DHUL_HIJJAH, DayMath.adding(-40, first), 0))
    }

    @Test fun hijriOffsetShiftsTheWindow() {
        val first = ChallengeEngine.dayKey(ChallengeEngine.HijriDay(1448, 12, 1), 0)!!
        val shifted = ChallengeEngine.dayKey(ChallengeEngine.HijriDay(1448, 12, 1), -1)!!
        assertEquals(DayMath.adding(1, first), shifted)
    }

    @Test fun kahfRun() {
        val done = setOf("2026-11-27", "2026-12-04")
        assertEquals(2, ChallengeEngine.kahfRun(done, "2026-12-07"))
        assertEquals(2, ChallengeEngine.kahfRun(done, "2026-12-11"))
        assertEquals(3, ChallengeEngine.kahfRun(done + "2026-12-11", "2026-12-11"))
        assertEquals(0, ChallengeEngine.kahfRun(done, "2026-12-12"))
    }
}
