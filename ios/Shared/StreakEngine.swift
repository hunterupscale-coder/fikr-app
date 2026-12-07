import Foundation

/// Calendar-day keys ("yyyy-MM-dd") and the arithmetic on them.
///
/// Keys are always made in the phone's *current* time zone at the moment of the call, so moving
/// between time zones is handled. Arithmetic between keys happens in UTC, so daylight-saving
/// changes never skip or repeat a day.
enum DayMath {
    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    /// The key of the calendar day containing `date`, in `timeZone` (default: the current one).
    static func key(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return format(c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    static func format(_ year: Int, _ month: Int, _ day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Midnight UTC of the key's day (for arithmetic only).
    static func utcDate(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Start of the key's day in `timeZone` (for display and grace-window calculations).
    static func startOfDay(_ key: String, timeZone: TimeZone = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func adding(_ days: Int, to key: String) -> String {
        guard let date = utcDate(key), let moved = utc.date(byAdding: .day, value: days, to: date) else { return key }
        return Self.key(moved, timeZone: utc.timeZone)
    }

    /// Whole days from `a` to `b` (positive when `b` is later).
    static func days(from a: String, to b: String) -> Int {
        guard let da = utcDate(a), let db = utcDate(b) else { return 0 }
        return utc.dateComponents([.day], from: da, to: db).day ?? 0
    }

    /// "yyyy-MM" of a key.
    static func month(_ key: String) -> Substring { key.prefix(7) }
}

/// The streak rules, as a pure function of what was read. No storage, no clock: everything it
/// needs is passed in, so every rule is unit-tested.
///
/// Rules (see the habit plan):
/// - A day counts once at least one portion was read (`portions >= 1`).
/// - Two grace days to start with. A missed day uses one automatically and the streak survives.
///   Every 7 days read gives one back, up to 2.
/// - Excused days (menses, illness, travel) are neutral: they neither extend nor break a streak.
/// - Make-up: with no grace day left, reading 2 portions the next day recovers a missed day.
/// - Lifetime days, best streak and this month never reset.
enum StreakEngine {
    static let maxGraceDays = 2
    static let daysPerGraceRefill = 7
    static let maxExcusedDays = 10
    static let makeUpPortions = 2

    struct State: Equatable {
        /// Days read in the current run (grace and excused days don't add).
        var current = 0
        var best = 0
        /// Every day ever read. Never resets.
        var lifetime = 0
        /// Days read in today's calendar month.
        var thisMonth = 0
        var graceLeft = StreakEngine.maxGraceDays
        /// Days covered by a grace day (shown as a soft mark, not a gap).
        var graceDays: Set<String> = []
        /// Days recovered by reading twice the next day.
        var madeUpDays: Set<String> = []
        var isTodayRead = false
        /// Yesterday was missed and there is no grace day left: read `makeUpPortions` today to keep the streak.
        var needsMakeUp = false
        /// Portions still needed today to recover yesterday (0 when nothing to recover).
        var makeUpPortionsLeft = 0
        /// The streak that most recently ended, and the day it ended (for the "welcome back" flow).
        var lastBrokenStreak = 0
        var brokenOn: String?
    }

    /// - Parameters:
    ///   - portions: portions read per day key.
    ///   - excused: day keys marked as excused.
    ///   - today: today's key.
    static func evaluate(portions: [String: Int], excused: Set<String>, today: String) -> State {
        var state = State()
        let readDays = portions.filter { $0.value > 0 }.map(\.key)
        state.lifetime = readDays.filter { $0 <= today }.count
        state.thisMonth = readDays.filter { $0 <= today && DayMath.month($0) == DayMath.month(today) }.count
        state.isTodayRead = (portions[today] ?? 0) > 0

        guard let first = readDays.min(), first <= today else { return state }

        var grace = maxGraceDays
        var readSinceRefill = 0
        var run = 0
        var day = first
        let yesterday = DayMath.adding(-1, to: today)

        while day <= today {
            let read = portions[day] ?? 0
            if read > 0 {
                run += 1
                state.best = max(state.best, run)
                readSinceRefill += 1
                if readSinceRefill >= daysPerGraceRefill {
                    readSinceRefill = 0
                    grace = min(maxGraceDays, grace + 1)
                }
            } else if excused.contains(day) || day == today {
                // Neutral, or today still in progress.
            } else if run == 0 {
                // Nothing to protect.
            } else if grace > 0 {
                grace -= 1
                state.graceDays.insert(day)
            } else {
                let next = DayMath.adding(1, to: day)
                let nextPortions = portions[next] ?? 0
                if nextPortions >= makeUpPortions {
                    state.madeUpDays.insert(day)
                } else if day == yesterday {
                    // Today can still recover it.
                    state.needsMakeUp = true
                    state.makeUpPortionsLeft = makeUpPortions - nextPortions
                } else {
                    state.lastBrokenStreak = run
                    state.brokenOn = day
                    // A fresh start gets fresh grace days.
                    run = 0
                    readSinceRefill = 0
                    grace = maxGraceDays
                }
            }
            day = DayMath.adding(1, to: day)
        }

        state.current = run
        state.graceLeft = grace
        return state
    }

    /// Streak lengths that get a bigger moment.
    static let milestones = [3, 7, 30, 40, 100, 365]

    /// The milestone reached when a streak goes from `before` to `after` (nil if none).
    static func milestone(from before: Int, to after: Int) -> Int? {
        guard after > before else { return nil }
        return milestones.last { $0 > before && $0 <= after }
    }

    /// Which day a reading finished at `now` counts for.
    ///
    /// The day turns at midnight, but until Fajr (or 4 am when Fajr is unknown) a reading still
    /// counts for yesterday, if yesterday hasn't been read yet. This keeps late-night readers
    /// from losing a streak to the clock.
    static func creditDay(now: Date, fajr: Date?, timeZone: TimeZone = .current,
                          isRead: (String) -> Bool) -> String {
        let today = DayMath.key(now, timeZone: timeZone)
        let cutoff: Date
        if let fajr, DayMath.key(fajr, timeZone: timeZone) == today {
            cutoff = fajr
        } else {
            cutoff = (DayMath.startOfDay(today, timeZone: timeZone) ?? now).addingTimeInterval(4 * 3600)
        }
        guard now < cutoff else { return today }
        let yesterday = DayMath.adding(-1, to: today)
        return isRead(yesterday) ? today : yesterday
    }

    /// The excused days of a pause starting at `start`, capped at `maxExcusedDays`, up to `end`
    /// (inclusive) or today if it is still running.
    static func excusedRange(start: String, end: String?, today: String) -> [String] {
        let last = min(end ?? today, today, DayMath.adding(maxExcusedDays - 1, to: start))
        guard start <= last else { return [] }
        var days: [String] = []
        var day = start
        while day <= last {
            days.append(day)
            day = DayMath.adding(1, to: day)
        }
        return days
    }
}
