import Foundation

/// Where a reading happened.
enum ReadingSource: String, Codable {
    /// Today's portion from the pause screen, Home or a reminder.
    case portion
    /// Free reading in the surah reader (counts after a few ayat).
    case surah
    /// Imported from the old completed-days list.
    case migrated
}

/// A saved reflection: the passage, the question asked, and the user's answer.
struct JournalEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var reference: String
    var question: String
    var answer: String
}

/// One calendar day of reading.
struct ReadingDay: Codable, Equatable {
    var portions = 0
    var ayat = 0
    var seconds = 0
    var sources: Set<ReadingSource> = []
    /// What stayed with the user (the reflection they chose). Stays on the phone.
    var reflections: [String] = []
    /// Journal entries (optional so older saved days still decode).
    var journal: [JournalEntry]? = nil
}

/// A pause from counting (menses, illness, travel): up to `StreakEngine.maxExcusedDays` days.
struct ExcusedPause: Codable, Equatable {
    enum Reason: String, Codable, CaseIterable, Identifiable {
        case menses, illness, travel, other
        var id: String { rawValue }
        var title: String {
            switch self {
            case .menses: return "Menstruation"
            case .illness: return "Illness"
            case .travel: return "Travel"
            case .other: return "Something else"
            }
        }
    }

    var start: String
    /// Inclusive. Nil while it's running (it still stops after `StreakEngine.maxExcusedDays` days).
    var end: String?
    var reason: Reason
}

/// Every day's reading, kept in the App Group so widgets can show the streak.
/// On the device only; nothing here is sent anywhere.
final class ReadingLog {
    static let shared = ReadingLog()

    private let defaults: UserDefaults
    private enum Key {
        static let days = "readingDays"
        static let pauses = "excusedPauses"
        static let migrated = "readingLogMigrated"
        static let welcomeBackSeen = "welcomeBackSeen"
    }

    init(defaults: UserDefaults = UserDefaults(suiteName: AppGroup.id) ?? .standard) {
        self.defaults = defaults
    }

    var days: [String: ReadingDay] {
        get {
            guard let data = defaults.data(forKey: Key.days),
                  let value = try? JSONDecoder().decode([String: ReadingDay].self, from: data) else { return [:] }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: Key.days) }
        }
    }

    var pauses: [ExcusedPause] {
        get {
            guard let data = defaults.data(forKey: Key.pauses),
                  let value = try? JSONDecoder().decode([ExcusedPause].self, from: data) else { return [] }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: Key.pauses) }
        }
    }

    /// The day the "welcome back" card was dismissed for (so it shows once per break).
    var welcomeBackSeen: String? {
        get { defaults.string(forKey: Key.welcomeBackSeen) }
        set { defaults.set(newValue, forKey: Key.welcomeBackSeen) }
    }

    /// One-time import of the days completed before the reading log existed.
    func migrate(completedDays: Set<String>) {
        guard !defaults.bool(forKey: Key.migrated) else { return }
        var all = days
        for key in completedDays where all[key] == nil {
            all[key] = ReadingDay(portions: 1, sources: [.migrated])
        }
        days = all
        defaults.set(true, forKey: Key.migrated)
    }

    /// Records a reading for `day`.
    func record(day: String, ayat: Int, seconds: Int, source: ReadingSource,
                countsAsPortion: Bool = true, reflection: String? = nil, journal: JournalEntry? = nil) {
        var all = days
        var entry = all[day] ?? ReadingDay()
        if countsAsPortion { entry.portions += 1 }
        entry.ayat += ayat
        entry.seconds += seconds
        entry.sources.insert(source)
        if let reflection, !reflection.isEmpty { entry.reflections.append(reflection) }
        if let journal { entry.journal = (entry.journal ?? []) + [journal] }
        all[day] = entry
        days = all
    }

    /// Adds a journal entry without counting a reading (e.g. a finished challenge).
    func addJournal(_ entry: JournalEntry, day: String) {
        var all = days
        var value = all[day] ?? ReadingDay()
        value.journal = (value.journal ?? []) + [entry]
        all[day] = value
        days = all
    }

    /// Every journal entry, newest first.
    var journalEntries: [JournalEntry] {
        days.values.flatMap { $0.journal ?? [] }.sorted { $0.date > $1.date }
    }

    func isRead(_ day: String) -> Bool { (days[day]?.portions ?? 0) > 0 }

    // MARK: Excused pause

    func activePause(today: String) -> ExcusedPause? {
        guard let last = pauses.last, last.end == nil else { return nil }
        let range = StreakEngine.excusedRange(start: last.start, end: nil, today: today)
        // Past the cap: it has ended on its own.
        return range.last == today ? last : nil
    }

    func startPause(reason: ExcusedPause.Reason, today: String) {
        guard activePause(today: today) == nil else { return }
        closeOpenPause(today: today)
        pauses.append(ExcusedPause(start: today, end: nil, reason: reason))
    }

    /// Ends the running pause. Today is no longer excused (it counts again from today).
    func endPause(today: String) {
        var all = pauses
        guard let index = all.indices.last, all[index].end == nil else { return }
        let yesterday = DayMath.adding(-1, to: today)
        if yesterday < all[index].start {
            all.remove(at: index)
        } else {
            all[index].end = yesterday
        }
        pauses = all
    }

    /// A pause that ran past its cap gets its end written down.
    private func closeOpenPause(today: String) {
        var all = pauses
        guard let index = all.indices.last, all[index].end == nil else { return }
        let range = StreakEngine.excusedRange(start: all[index].start, end: nil, today: today)
        all[index].end = range.last ?? all[index].start
        pauses = all
    }

    func excusedDays(today: String) -> Set<String> {
        Set(pauses.flatMap { StreakEngine.excusedRange(start: $0.start, end: $0.end, today: today) })
    }

    // MARK: Streak

    func streak(today: String = DayMath.key(Date())) -> StreakEngine.State {
        StreakEngine.evaluate(portions: days.mapValues(\.portions),
                              excused: excusedDays(today: today), today: today)
    }
}
