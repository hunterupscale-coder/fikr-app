import XCTest

final class StreakEngineTests: XCTestCase {
    // MARK: Helpers

    /// Portions for consecutive days starting at `start`; 0 = missed.
    private func log(from start: String, _ counts: [Int]) -> [String: Int] {
        var result: [String: Int] = [:]
        for (i, n) in counts.enumerated() where n > 0 { result[DayMath.adding(i, to: start)] = n }
        return result
    }

    private func evaluate(_ counts: [Int], excused: Set<String> = [], start: String = "2026-03-01") -> StreakEngine.State {
        let today = DayMath.adding(counts.count - 1, to: start)
        return StreakEngine.evaluate(portions: log(from: start, counts), excused: excused, today: today)
    }

    // MARK: Day math

    func testAddingCrossesMonthAndLeapDay() {
        XCTAssertEqual(DayMath.adding(1, to: "2028-02-28"), "2028-02-29")
        XCTAssertEqual(DayMath.adding(1, to: "2026-12-31"), "2027-01-01")
        XCTAssertEqual(DayMath.adding(-1, to: "2026-03-01"), "2026-02-28")
        XCTAssertEqual(DayMath.days(from: "2026-01-01", to: "2026-03-01"), 59)
    }

    func testKeyUsesGivenTimeZone() {
        // 2026-06-01 23:30 UTC is already June 2 in Dubai and still June 1 in New York.
        let date = ISO8601DateFormatter().date(from: "2026-06-01T23:30:00Z")!
        XCTAssertEqual(DayMath.key(date, timeZone: TimeZone(identifier: "Asia/Dubai")!), "2026-06-02")
        XCTAssertEqual(DayMath.key(date, timeZone: TimeZone(identifier: "America/New_York")!), "2026-06-01")
    }

    func testDSTDaysAreNotSkippedOrRepeated() {
        // US spring forward 2026-03-08, fall back 2026-11-01.
        let ny = TimeZone(identifier: "America/New_York")!
        for key in ["2026-03-08", "2026-11-01"] {
            let start = DayMath.startOfDay(key, timeZone: ny)!
            XCTAssertEqual(DayMath.key(start, timeZone: ny), key)
            XCTAssertEqual(DayMath.key(start.addingTimeInterval(23 * 3600 - 1), timeZone: ny), key)
        }
        XCTAssertEqual(evaluate([1, 1, 1], start: "2026-03-07").current, 3)
        XCTAssertEqual(evaluate([1, 1, 1], start: "2026-10-31").current, 3)
    }

    // MARK: Basic streak

    func testEmptyLog() {
        let s = StreakEngine.evaluate(portions: [:], excused: [], today: "2026-03-01")
        XCTAssertEqual(s.current, 0)
        XCTAssertEqual(s.lifetime, 0)
        XCTAssertEqual(s.graceLeft, 2)
    }

    func testConsecutiveDays() {
        let s = evaluate([1, 1, 1, 1])
        XCTAssertEqual(s.current, 4)
        XCTAssertEqual(s.best, 4)
        XCTAssertTrue(s.isTodayRead)
    }

    func testTodayNotYetReadDoesNotBreak() {
        let s = evaluate([1, 1, 1, 0])
        XCTAssertEqual(s.current, 3)
        XCTAssertFalse(s.isTodayRead)
        XCTAssertEqual(s.graceLeft, 2, "today in progress must not use a grace day")
    }

    // MARK: Grace days

    func testOneMissedDayUsesGrace() {
        let s = evaluate([1, 1, 0, 1])
        XCTAssertEqual(s.current, 3, "grace day keeps the run, but doesn't add to it")
        XCTAssertEqual(s.graceLeft, 1)
        XCTAssertEqual(s.graceDays, ["2026-03-03"])
    }

    func testTwoGraceDaysThenBreak() {
        // 3 misses in a row: 2 grace, then the third (not yesterday, next day 1 portion) breaks.
        let s = evaluate([1, 1, 0, 0, 0, 1, 1])
        XCTAssertEqual(s.current, 2)
        XCTAssertEqual(s.best, 2)
        XCTAssertEqual(s.lastBrokenStreak, 2)
        XCTAssertEqual(s.brokenOn, "2026-03-05")
        XCTAssertEqual(s.graceLeft, 2, "a fresh start gets fresh grace days")
    }

    func testGraceRefillsAfterSevenDaysRead() {
        // Use both, then read 7 days: one comes back.
        let s = evaluate([1, 0, 0] + Array(repeating: 1, count: 7))
        XCTAssertEqual(s.graceLeft, 1)
        XCTAssertEqual(s.current, 8)
    }

    func testGraceNeverExceedsMax() {
        let s = evaluate(Array(repeating: 1, count: 30))
        XCTAssertEqual(s.graceLeft, StreakEngine.maxGraceDays)
    }

    func testMissedDaysBeforeAnyReadingDontUseGrace() {
        let s = StreakEngine.evaluate(portions: ["2026-03-05": 1], excused: [], today: "2026-03-05")
        XCTAssertEqual(s.graceLeft, 2)
        XCTAssertEqual(s.current, 1)
    }

    // MARK: Make-up reading

    func testYesterdayMissedWithoutGraceNeedsMakeUp() {
        // Use both grace days, read, then miss yesterday; today nothing yet.
        let s = evaluate([1, 0, 0, 1, 0, 0])
        XCTAssertTrue(s.needsMakeUp)
        XCTAssertEqual(s.makeUpPortionsLeft, 2)
        XCTAssertEqual(s.current, 2, "not broken while today can still recover it")
    }

    func testMakeUpOnePortionLeft() {
        let s = evaluate([1, 0, 0, 1, 0, 1])
        XCTAssertTrue(s.needsMakeUp)
        XCTAssertEqual(s.makeUpPortionsLeft, 1)
    }

    func testMakeUpRecoversYesterday() {
        let s = evaluate([1, 0, 0, 1, 0, 2])
        XCTAssertFalse(s.needsMakeUp)
        XCTAssertEqual(s.madeUpDays, ["2026-03-05"])
        XCTAssertEqual(s.current, 3)
    }

    func testMissedMakeUpBreaksTheNextDay() {
        let s = evaluate([1, 0, 0, 1, 0, 1, 0])
        XCTAssertEqual(s.current, 1, "the make-up day still counts as a read day after the break")
        XCTAssertEqual(s.lastBrokenStreak, 2)
    }

    // MARK: Excused days

    func testExcusedDaysAreNeutral() {
        let start = "2026-03-01"
        let excused: Set<String> = [DayMath.adding(2, to: start), DayMath.adding(3, to: start), DayMath.adding(4, to: start)]
        let s = evaluate([1, 1, 0, 0, 0, 1], excused: excused, start: start)
        XCTAssertEqual(s.current, 3)
        XCTAssertEqual(s.graceLeft, 2)
    }

    func testReadingOnAnExcusedDayStillCounts() {
        let s = evaluate([1, 1, 1], excused: ["2026-03-02"])
        XCTAssertEqual(s.current, 3)
    }

    func testExcusedRangeIsCapped() {
        let range = StreakEngine.excusedRange(start: "2026-03-01", end: nil, today: "2026-03-30")
        XCTAssertEqual(range.count, StreakEngine.maxExcusedDays)
        XCTAssertEqual(range.last, "2026-03-10")
        XCTAssertEqual(StreakEngine.excusedRange(start: "2026-03-01", end: "2026-03-03", today: "2026-03-30").count, 3)
        XCTAssertEqual(StreakEngine.excusedRange(start: "2026-03-05", end: nil, today: "2026-03-06").count, 2)
    }

    // MARK: Totals that never reset

    func testLifetimeBestAndMonth() {
        // Feb 26–28 read, Mar 1–4 missed (2 grace, then a break), Mar 5 read.
        let s = evaluate([1, 1, 1, 0, 0, 0, 0, 1], start: "2026-02-26")
        XCTAssertEqual(s.lifetime, 4)
        XCTAssertEqual(s.best, 3)
        XCTAssertEqual(s.current, 1)
        XCTAssertEqual(s.thisMonth, 1, "only March 5 is in today's month")
    }

    func testFutureEntriesIgnored() {
        let s = StreakEngine.evaluate(portions: ["2026-03-01": 1, "2026-03-09": 1], excused: [], today: "2026-03-01")
        XCTAssertEqual(s.lifetime, 1)
        XCTAssertEqual(s.current, 1)
    }

    // MARK: Milestones

    func testMilestones() {
        XCTAssertEqual(StreakEngine.milestone(from: 2, to: 3), 3)
        XCTAssertEqual(StreakEngine.milestone(from: 6, to: 7), 7)
        XCTAssertNil(StreakEngine.milestone(from: 7, to: 8))
        XCTAssertNil(StreakEngine.milestone(from: 7, to: 7), "a second reading the same day is not a new milestone")
        XCTAssertEqual(StreakEngine.milestone(from: 39, to: 40), 40)
        XCTAssertEqual(StreakEngine.milestone(from: 364, to: 365), 365)
    }

    // MARK: Fajr grace window

    private let london = TimeZone(identifier: "Europe/London")!

    private func time(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    func testBeforeFajrCreditsYesterdayIfUnread() {
        let now = time("2026-03-10T03:00:00Z")
        let fajr = time("2026-03-10T04:50:00Z")
        let day = StreakEngine.creditDay(now: now, fajr: fajr, timeZone: london) { _ in false }
        XCTAssertEqual(day, "2026-03-09")
    }

    func testBeforeFajrCreditsTodayIfYesterdayAlreadyRead() {
        let now = time("2026-03-10T03:00:00Z")
        let fajr = time("2026-03-10T04:50:00Z")
        let day = StreakEngine.creditDay(now: now, fajr: fajr, timeZone: london) { $0 == "2026-03-09" }
        XCTAssertEqual(day, "2026-03-10")
    }

    func testAfterFajrCreditsToday() {
        let now = time("2026-03-10T05:00:00Z")
        let fajr = time("2026-03-10T04:50:00Z")
        XCTAssertEqual(StreakEngine.creditDay(now: now, fajr: fajr, timeZone: london) { _ in false }, "2026-03-10")
    }

    func testUnknownFajrFallsBackToFourAM() {
        XCTAssertEqual(StreakEngine.creditDay(now: time("2026-03-10T03:59:00Z"), fajr: nil, timeZone: london) { _ in false }, "2026-03-09")
        XCTAssertEqual(StreakEngine.creditDay(now: time("2026-03-10T04:01:00Z"), fajr: nil, timeZone: london) { _ in false }, "2026-03-10")
    }

    func testFajrFromAnotherDayIsIgnored() {
        // A stale Fajr (yesterday's) must not stretch the window: fall back to 4 am.
        let now = time("2026-03-10T03:00:00Z")
        let staleFajr = time("2026-03-09T04:50:00Z")
        XCTAssertEqual(StreakEngine.creditDay(now: now, fajr: staleFajr, timeZone: london) { _ in false }, "2026-03-09")
        XCTAssertEqual(StreakEngine.creditDay(now: time("2026-03-10T10:00:00Z"), fajr: staleFajr, timeZone: london) { _ in false }, "2026-03-10")
    }
}
