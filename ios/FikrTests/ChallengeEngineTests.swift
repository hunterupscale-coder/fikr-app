import XCTest

final class ChallengeEngineTests: XCTestCase {
    private func enrollment(_ kind: ChallengeKind, start: String = "2026-03-01") -> ChallengeEnrollment {
        ChallengeEnrollment(kind: kind, start: start, joinedOn: start)
    }

    private func days(_ offsets: [Int], from start: String = "2026-03-01") -> Set<String> {
        Set(offsets.map { DayMath.adding($0, to: start) })
    }

    func testProgressMidway() {
        let p = ChallengeEngine.progress(enrollment(.shawwal), read: days([0, 1, 2]), kept: [], today: "2026-03-04")
        XCTAssertEqual(p.days, [.read, .read, .read, .today, .upcoming, .upcoming])
        XCTAssertEqual(p.counted, 3)
        XCTAssertEqual(p.dayNumber, 4)
        XCTAssertFalse(p.isComplete)
        XCTAssertFalse(p.isBroken)
        XCTAssertFalse(p.isOver)
    }

    func testKeptDaysCount() {
        // Day 3 was a grace day: still complete.
        let p = ChallengeEngine.progress(enrollment(.shawwal), read: days([0, 1, 3, 4, 5]), kept: days([2]), today: "2026-03-06")
        XCTAssertEqual(p.counted, 6)
        XCTAssertEqual(p.read, 5)
        XCTAssertTrue(p.isComplete)
    }

    func testMissedDayBreaks() {
        let p = ChallengeEngine.progress(enrollment(.shawwal), read: days([0, 2, 3]), kept: [], today: "2026-03-04")
        XCTAssertTrue(p.isBroken)
        XCTAssertFalse(p.isComplete)
    }

    func testYesterdayMissedCanStillBeSaved() {
        let p = ChallengeEngine.progress(enrollment(.shawwal), read: days([0, 1]), kept: [], today: "2026-03-04")
        XCTAssertEqual(p.days[2], .missed)
        XCTAssertFalse(p.isBroken, "a make-up reading today can still keep yesterday")
    }

    func testOverAfterWindow() {
        let p = ChallengeEngine.progress(enrollment(.shawwal), read: days([0, 1]), kept: [], today: "2026-03-20")
        XCTAssertTrue(p.isOver)
        XCTAssertNil(p.dayNumber)
        XCTAssertEqual(p.read, 2)
    }

    func testComebackIsSevenDaysFromToday() {
        XCTAssertEqual(enrollment(.comeback).end, "2026-03-07")
        let today = date("2026-05-02")
        XCTAssertEqual(ChallengeEngine.offer(.comeback, today: today, offset: 0), "2026-05-02")
    }

    func testFortyLength() {
        XCTAssertEqual(enrollment(.forty).end, "2026-04-09")
    }

    // MARK: Offers

    private func date(_ key: String) -> Date { DayMath.startOfDay(key)!.addingTimeInterval(12 * 3600) }

    func testShawwalOfferedAfterEidOnly() {
        let eid = ChallengeEngine.dayKey(of: .init(year: 1448, month: 10, day: 1), offset: 0)!
        XCTAssertEqual(ChallengeEngine.offer(.shawwal, today: date(eid), offset: 0), eid)
        XCTAssertNil(ChallengeEngine.offer(.shawwal, today: date(DayMath.adding(-2, to: eid)), offset: 0), "still Ramadan")
        XCTAssertNil(ChallengeEngine.offer(.shawwal, today: date(DayMath.adding(26, to: eid)), offset: 0), "too late to fit six days")
    }

    func testDhulHijjahStartsOnTheFirst() {
        let first = ChallengeEngine.dayKey(of: .init(year: 1448, month: 12, day: 1), offset: 0)!
        XCTAssertEqual(ChallengeEngine.offer(.dhulHijjah, today: date(DayMath.adding(-5, to: first)), offset: 0), first)
        XCTAssertEqual(ChallengeEngine.offer(.dhulHijjah, today: date(DayMath.adding(4, to: first)), offset: 0), first)
        XCTAssertNil(ChallengeEngine.offer(.dhulHijjah, today: date(DayMath.adding(9, to: first)), offset: 0), "the 10th is too late")
        XCTAssertNil(ChallengeEngine.offer(.dhulHijjah, today: date(DayMath.adding(-40, to: first)), offset: 0))
    }

    func testHijriOffsetShiftsTheWindow() {
        let first = ChallengeEngine.dayKey(of: .init(year: 1448, month: 12, day: 1), offset: 0)!
        let shifted = ChallengeEngine.dayKey(of: .init(year: 1448, month: 12, day: 1), offset: -1)!
        XCTAssertEqual(shifted, DayMath.adding(1, to: first))
    }

    // MARK: Kahf

    func testKahfRun() {
        // 2026-12-04 and 2026-12-11 are Fridays.
        let done: Set<String> = ["2026-11-27", "2026-12-04"]
        XCTAssertEqual(ChallengeEngine.kahfRun(done: done, today: "2026-12-07"), 2)
        XCTAssertEqual(ChallengeEngine.kahfRun(done: done, today: "2026-12-11"), 2, "this Friday not read yet doesn't break it")
        XCTAssertEqual(ChallengeEngine.kahfRun(done: done.union(["2026-12-11"]), today: "2026-12-11"), 3)
        XCTAssertEqual(ChallengeEngine.kahfRun(done: done, today: "2026-12-12"), 0, "last Friday was missed")
    }
}
