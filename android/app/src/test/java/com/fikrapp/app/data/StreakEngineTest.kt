package com.fikrapp.app.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

/** Port of ios/FikrTests/StreakEngineTests.swift — the Android rules must match iOS exactly. */
class StreakEngineTest {
    private fun log(start: String, counts: List<Int>): Map<String, Int> =
        counts.withIndex().filter { it.value > 0 }.associate { DayMath.adding(it.index, start) to it.value }

    private fun evaluate(counts: List<Int>, excused: Set<String> = emptySet(), start: String = "2026-03-01"): StreakEngine.State {
        val today = DayMath.adding(counts.size - 1, start)
        return StreakEngine.evaluate(log(start, counts), excused, today)
    }

    private fun millis(iso: String) = Instant.parse(iso).toEpochMilli()

    // Day math

    @Test fun addingCrossesMonthAndLeapDay() {
        assertEquals("2028-02-29", DayMath.adding(1, "2028-02-28"))
        assertEquals("2027-01-01", DayMath.adding(1, "2026-12-31"))
        assertEquals("2026-02-28", DayMath.adding(-1, "2026-03-01"))
        assertEquals(59, DayMath.days("2026-01-01", "2026-03-01"))
    }

    @Test fun keyUsesGivenTimeZone() {
        val t = millis("2026-06-01T23:30:00Z")
        assertEquals("2026-06-02", DayMath.key(t, ZoneId.of("Asia/Dubai")))
        assertEquals("2026-06-01", DayMath.key(t, ZoneId.of("America/New_York")))
    }

    @Test fun dstDaysAreNotSkippedOrRepeated() {
        val ny = ZoneId.of("America/New_York")
        for (key in listOf("2026-03-08", "2026-11-01")) {
            val start = DayMath.startOfDay(key, ny)!!
            assertEquals(key, DayMath.key(start, ny))
            assertEquals(key, DayMath.key(start + 23 * 3_600_000L - 1_000, ny))
        }
        assertEquals(3, evaluate(listOf(1, 1, 1), start = "2026-03-07").current)
        assertEquals(3, evaluate(listOf(1, 1, 1), start = "2026-10-31").current)
    }

    // Basic streak

    @Test fun emptyLog() {
        val s = StreakEngine.evaluate(emptyMap(), emptySet(), "2026-03-01")
        assertEquals(0, s.current); assertEquals(0, s.lifetime); assertEquals(2, s.graceLeft)
    }

    @Test fun consecutiveDays() {
        val s = evaluate(listOf(1, 1, 1, 1))
        assertEquals(4, s.current); assertEquals(4, s.best); assertTrue(s.isTodayRead)
    }

    @Test fun todayNotYetReadDoesNotBreak() {
        val s = evaluate(listOf(1, 1, 1, 0))
        assertEquals(3, s.current); assertFalse(s.isTodayRead); assertEquals(2, s.graceLeft)
    }

    // Grace days

    @Test fun oneMissedDayUsesGrace() {
        val s = evaluate(listOf(1, 1, 0, 1))
        assertEquals(3, s.current); assertEquals(1, s.graceLeft); assertEquals(setOf("2026-03-03"), s.graceDays)
    }

    @Test fun twoGraceDaysThenBreak() {
        val s = evaluate(listOf(1, 1, 0, 0, 0, 1, 1))
        assertEquals(2, s.current); assertEquals(2, s.best); assertEquals(2, s.lastBrokenStreak)
        assertEquals("2026-03-05", s.brokenOn); assertEquals(2, s.graceLeft)
    }

    @Test fun graceRefillsAfterSevenDaysRead() {
        val s = evaluate(listOf(1, 0, 0) + List(7) { 1 })
        assertEquals(1, s.graceLeft); assertEquals(8, s.current)
    }

    @Test fun graceNeverExceedsMax() {
        assertEquals(StreakEngine.MAX_GRACE_DAYS, evaluate(List(30) { 1 }).graceLeft)
    }

    @Test fun missedDaysBeforeAnyReadingDontUseGrace() {
        val s = StreakEngine.evaluate(mapOf("2026-03-05" to 1), emptySet(), "2026-03-05")
        assertEquals(2, s.graceLeft); assertEquals(1, s.current)
    }

    // Make-up reading

    @Test fun yesterdayMissedWithoutGraceNeedsMakeUp() {
        val s = evaluate(listOf(1, 0, 0, 1, 0, 0))
        assertTrue(s.needsMakeUp); assertEquals(2, s.makeUpPortionsLeft); assertEquals(2, s.current)
    }

    @Test fun makeUpOnePortionLeft() {
        val s = evaluate(listOf(1, 0, 0, 1, 0, 1))
        assertTrue(s.needsMakeUp); assertEquals(1, s.makeUpPortionsLeft)
    }

    @Test fun makeUpRecoversYesterday() {
        val s = evaluate(listOf(1, 0, 0, 1, 0, 2))
        assertFalse(s.needsMakeUp); assertEquals(setOf("2026-03-05"), s.madeUpDays); assertEquals(3, s.current)
    }

    @Test fun missedMakeUpBreaksTheNextDay() {
        val s = evaluate(listOf(1, 0, 0, 1, 0, 1, 0))
        assertEquals(1, s.current); assertEquals(2, s.lastBrokenStreak)
    }

    // Excused days

    @Test fun excusedDaysAreNeutral() {
        val start = "2026-03-01"
        val excused = setOf(DayMath.adding(2, start), DayMath.adding(3, start), DayMath.adding(4, start))
        val s = evaluate(listOf(1, 1, 0, 0, 0, 1), excused, start)
        assertEquals(3, s.current); assertEquals(2, s.graceLeft)
    }

    @Test fun readingOnAnExcusedDayStillCounts() {
        assertEquals(3, evaluate(listOf(1, 1, 1), setOf("2026-03-02")).current)
    }

    @Test fun excusedRangeIsCapped() {
        val range = StreakEngine.excusedRange("2026-03-01", null, "2026-03-30")
        assertEquals(StreakEngine.MAX_EXCUSED_DAYS, range.size)
        assertEquals("2026-03-10", range.last())
        assertEquals(3, StreakEngine.excusedRange("2026-03-01", "2026-03-03", "2026-03-30").size)
        assertEquals(2, StreakEngine.excusedRange("2026-03-05", null, "2026-03-06").size)
    }

    // Totals that never reset

    @Test fun lifetimeBestAndMonth() {
        val s = evaluate(listOf(1, 1, 1, 0, 0, 0, 0, 1), start = "2026-02-26")
        assertEquals(4, s.lifetime); assertEquals(3, s.best); assertEquals(1, s.current); assertEquals(1, s.thisMonth)
    }

    @Test fun futureEntriesIgnored() {
        val s = StreakEngine.evaluate(mapOf("2026-03-01" to 1, "2026-03-09" to 1), emptySet(), "2026-03-01")
        assertEquals(1, s.lifetime); assertEquals(1, s.current)
    }

    // Milestones

    @Test fun milestones() {
        assertEquals(3, StreakEngine.milestone(2, 3))
        assertEquals(7, StreakEngine.milestone(6, 7))
        assertNull(StreakEngine.milestone(7, 8))
        assertNull(StreakEngine.milestone(7, 7))
        assertEquals(40, StreakEngine.milestone(39, 40))
        assertEquals(365, StreakEngine.milestone(364, 365))
    }

    // Fajr grace window

    private val london = ZoneId.of("Europe/London")

    @Test fun beforeFajrCreditsYesterdayIfUnread() {
        assertEquals("2026-03-09", StreakEngine.creditDay(millis("2026-03-10T03:00:00Z"), millis("2026-03-10T04:50:00Z"), london) { false })
    }

    @Test fun beforeFajrCreditsTodayIfYesterdayAlreadyRead() {
        assertEquals("2026-03-10", StreakEngine.creditDay(millis("2026-03-10T03:00:00Z"), millis("2026-03-10T04:50:00Z"), london) { it == "2026-03-09" })
    }

    @Test fun afterFajrCreditsToday() {
        assertEquals("2026-03-10", StreakEngine.creditDay(millis("2026-03-10T05:00:00Z"), millis("2026-03-10T04:50:00Z"), london) { false })
    }

    @Test fun unknownFajrFallsBackToFourAM() {
        assertEquals("2026-03-09", StreakEngine.creditDay(millis("2026-03-10T03:59:00Z"), null, london) { false })
        assertEquals("2026-03-10", StreakEngine.creditDay(millis("2026-03-10T04:01:00Z"), null, london) { false })
    }

    @Test fun fajrFromAnotherDayIsIgnored() {
        val stale = millis("2026-03-09T04:50:00Z")
        assertEquals("2026-03-09", StreakEngine.creditDay(millis("2026-03-10T03:00:00Z"), stale, london) { false })
        assertEquals("2026-03-10", StreakEngine.creditDay(millis("2026-03-10T10:00:00Z"), stale, london) { false })
    }
}
