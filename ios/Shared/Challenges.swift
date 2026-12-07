import Foundation

/// Time-boxed reading challenges. Each one is a window of days; a day counts when it's read,
/// or kept by the streak (a grace day, a made-up day or an excused day), so the challenge
/// forgives exactly what the streak forgives.
enum ChallengeKind: String, Codable, CaseIterable, Identifiable {
    /// Any time: 40 days in a row.
    case forty
    /// Straight after Eid al-Fitr: six days to keep Ramadan's light on.
    case shawwal
    /// The first ten days of Dhul Hijjah.
    case dhulHijjah
    /// After a break: seven days to settle back in (offered by the welcome-back card).
    case comeback

    var id: String { rawValue }

    var length: Int {
        switch self {
        case .forty: return 40
        case .shawwal: return 6
        case .dhulHijjah: return 10
        case .comeback: return 7
        }
    }

    var title: String {
        switch self {
        case .forty: return "40 days with the Quran"
        case .shawwal: return "Shawwal bridge"
        case .dhulHijjah: return "The ten days of Dhul Hijjah"
        case .comeback: return "7-day return"
        }
    }

    var summary: String {
        switch self {
        case .forty: return "Read every day for 40 days. Grace days and excused days still count."
        case .shawwal: return "Six days right after Eid, so Ramadan's reading doesn't stop with Ramadan."
        case .dhulHijjah: return "The best days of the year: read on each of the first ten days of Dhul Hijjah."
        case .comeback: return "Seven days to settle back in. Small is fine."
        }
    }

    /// Shown on the completion page.
    var reminder: (text: String, source: String) {
        switch self {
        case .forty, .comeback:
            return ("“The most beloved deeds to Allah are those done consistently, even if small.”", "Bukhari")
        case .shawwal:
            return ("“The most beloved deeds to Allah are those done consistently, even if small.”", "Bukhari")
        case .dhulHijjah:
            return ("“There are no days in which righteous deeds are more beloved to Allah than these ten days.”", "Bukhari")
        }
    }
}

/// A challenge the user joined.
struct ChallengeEnrollment: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: ChallengeKind
    /// First day of the window (for Dhul Hijjah, 1 Dhul Hijjah, which can be before the day they joined).
    var start: String
    var joinedOn: String
    /// Set once it's over: completed, or the window ended.
    var finishedOn: String?
    var completed = false

    var end: String { DayMath.adding(kind.length - 1, to: start) }
    var days: [String] { (0..<kind.length).map { DayMath.adding($0, to: start) } }
}

enum ChallengeEngine {
    enum DayState: Equatable {
        case read, kept, missed, today, upcoming
    }

    struct Progress: Equatable {
        var days: [DayState]
        /// Days that count (read or kept).
        var counted: Int
        /// Days actually read.
        var read: Int
        /// Which day of the challenge today is (1-based), nil outside the window.
        var dayNumber: Int?
        var isComplete: Bool
        /// A day was missed and not kept, so it can't be completed any more.
        var isBroken: Bool
        /// The window has passed.
        var isOver: Bool
    }

    static func progress(_ enrollment: ChallengeEnrollment, read: Set<String>, kept: Set<String>,
                         today: String) -> Progress {
        var states: [DayState] = []
        for day in enrollment.days {
            if read.contains(day) { states.append(.read) }
            else if day == today { states.append(.today) }
            else if day > today { states.append(.upcoming) }
            else if kept.contains(day) { states.append(.kept) }
            else { states.append(.missed) }
        }
        // Yesterday can still be saved today (a make-up reading), so only older misses end it.
        let yesterday = DayMath.adding(-1, to: today)
        let readCount = states.filter { $0 == .read }.count
        let counted = readCount + states.filter { $0 == .kept }.count
        let index = DayMath.days(from: enrollment.start, to: today)
        let dayNumber = (0..<enrollment.kind.length).contains(index) ? index + 1 : nil
        return Progress(days: states, counted: counted, read: readCount, dayNumber: dayNumber,
                        isComplete: counted == enrollment.kind.length,
                        isBroken: zip(enrollment.days, states).contains { $0.1 == .missed && $0.0 < yesterday },
                        isOver: today > enrollment.end)
    }

    // MARK: When challenges are offered

    struct HijriDay: Equatable {
        var year: Int, month: Int, day: Int
    }

    private static var hijriCalendar: Calendar {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = .current
        return calendar
    }

    /// Today's Hijri date, shifted by the user's moon-sighting adjustment.
    static func hijri(on date: Date, offset: Int) -> HijriDay? {
        let shifted = Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
        let parts = hijriCalendar.dateComponents([.year, .month, .day], from: shifted)
        guard let y = parts.year, let m = parts.month, let d = parts.day else { return nil }
        return HijriDay(year: y, month: m, day: d)
    }

    /// The Gregorian day key of a Hijri date, undoing the user's adjustment.
    static func dayKey(of hijri: HijriDay, offset: Int) -> String? {
        guard let date = hijriCalendar.date(from: DateComponents(year: hijri.year, month: hijri.month, day: hijri.day)),
              let shifted = Calendar.current.date(byAdding: .day, value: -offset, to: date) else { return nil }
        return DayMath.key(shifted)
    }

    /// The window a challenge would cover if joined today, or nil when it isn't on offer.
    static func offer(_ kind: ChallengeKind, today: Date, offset: Int) -> String? {
        let todayKey = DayMath.key(today)
        switch kind {
        case .forty, .comeback:
            return todayKey
        case .shawwal:
            // From Eid to the 24th, so all six days still fit in Shawwal.
            guard let h = hijri(on: today, offset: offset), h.month == 10, h.day <= 24 else { return nil }
            return todayKey
        case .dhulHijjah:
            // From ten days before until the 9th, starting on 1 Dhul Hijjah.
            guard let h = hijri(on: today, offset: offset) else { return nil }
            if h.month == 12, h.day <= 9 {
                return dayKey(of: HijriDay(year: h.year, month: 12, day: 1), offset: offset)
            }
            if h.month == 11, h.day >= 20 {
                return dayKey(of: HijriDay(year: h.year, month: 12, day: 1), offset: offset)
            }
            return nil
        }
    }

    // MARK: Kahf Fridays

    /// Fridays in a row with Al-Kahf read, counting back from the most recent Friday.
    /// This Friday, if it isn't done yet, doesn't break the run.
    static func kahfRun(done: Set<String>, today: String) -> Int {
        guard let todayDate = DayMath.startOfDay(today) else { return 0 }
        let weekday = Calendar.current.component(.weekday, from: todayDate) // Friday = 6
        let back = (weekday - 6 + 7) % 7
        var friday = DayMath.adding(-back, to: today)
        if !done.contains(friday) && friday == today { friday = DayMath.adding(-7, to: friday) }
        var run = 0
        while done.contains(friday) {
            run += 1
            friday = DayMath.adding(-7, to: friday)
        }
        return run
    }

    /// Al-Kahf has 110 ayat; seeing this many of them on a Friday counts.
    static let kahfAyatNeeded = 100
}
