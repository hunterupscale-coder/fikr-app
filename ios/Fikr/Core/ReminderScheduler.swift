import Foundation
import UserNotifications

/// When the daily reminder comes.
struct ReminderSettings: Codable, Equatable {
    enum Anchor: String, Codable, CaseIterable, Identifiable {
        case afterFajr, afterIsha, custom
        var id: String { rawValue }
        var title: String {
            switch self {
            case .afterFajr: return "After Fajr"
            case .afterIsha: return "After Isha"
            case .custom: return "At a time I choose"
            }
        }
    }

    var isEnabled = false
    var anchor: Anchor = .afterFajr
    var hour = 8
    var minute = 0
    /// A second reminder in the evening, only on days not yet read.
    var streakSaver = true
    /// Friday morning: Surah Al-Kahf.
    var kahfFriday = true

    init() {}

    // Settings saved before a field existed still load, with that field at its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        anchor = try c.decodeIfPresent(Anchor.self, forKey: .anchor) ?? .afterFajr
        hour = try c.decodeIfPresent(Int.self, forKey: .hour) ?? 8
        minute = try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0
        streakSaver = try c.decodeIfPresent(Bool.self, forKey: .streakSaver) ?? true
        kahfFriday = try c.decodeIfPresent(Bool.self, forKey: .kahfFriday) ?? true
    }

    private static let key = "reminderSettings"

    static func load(_ defaults: UserDefaults = .standard) -> ReminderSettings {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(ReminderSettings.self, from: data) else { return ReminderSettings() }
        return value
    }

    func save(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}

/// Schedules local reminders for the next week: at most two a day (the anchor and the evening
/// streak saver), never on a day already read, and with gentle copy that rotates.
/// Rescheduled whenever the app opens, after every reading, and when settings change.
enum ReminderScheduler {
    private static let prefix = "fikr.reminder."
    static let daysAhead = 7
    /// The streak saver's time, and the latest anchor time that still leaves room for it.
    static let saverHour = 21
    static let fallbackFajr = (hour: 6, minute: 30)
    static let fallbackIsha = (hour: 21, minute: 0)

    struct Context {
        var settings: ReminderSettings
        var prayerSettings: PrayerSettings
        var isTodayRead: Bool
        var streak: Int
        var todayReference: String
        var isKahfDoneToday = false
    }

    static func reschedule(_ context: Context, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            guard context.settings.isEnabled else { return }
            for request in requests(context, now: now) { center.add(request) }
        }
    }

    /// The reminders to schedule (separate from the scheduling, so it's easy to reason about).
    static func requests(_ context: Context, now: Date) -> [UNNotificationRequest] {
        let calendar = Calendar.current
        var result: [UNNotificationRequest] = []
        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { continue }
            let isToday = offset == 0
            let dayIndex = calendar.ordinality(of: .day, in: .era, for: day) ?? offset

            // Friday morning: Al-Kahf (even when today's ayah is already read).
            if context.settings.kahfFriday, calendar.component(.weekday, from: day) == 6,
               !(isToday && context.isKahfDoneToday),
               let kahf = calendar.date(bySettingHour: kahfHour, minute: 0, second: 0, of: day), kahf > now {
                result.append(request(id: "kahf.\(DayKey.today(day))", title: "It's Friday: Surah Al-Kahf",
                                      body: kahfLine, at: kahf, route: ReadReminder.kahfRoute))
            }

            if isToday && context.isTodayRead { continue }

            if let anchor = anchorTime(on: day, context: context), anchor > now {
                let body = isToday ? "\(anchorLines[dayIndex % anchorLines.count]) · \(context.todayReference)"
                                   : anchorLines[dayIndex % anchorLines.count]
                result.append(request(id: "anchor.\(DayKey.today(day))", title: "Your minute with the Quran",
                                      body: body, at: anchor))
            }

            if context.settings.streakSaver,
               let saver = calendar.date(bySettingHour: saverHour, minute: 0, second: 0, of: day), saver > now {
                let anchor = anchorTime(on: day, context: context)
                // Skip when the anchor itself is in the evening: two reminders that close would nag.
                let anchorIsLate = anchor.map { saver.timeIntervalSince($0) < 90 * 60 } ?? false
                if !anchorIsLate {
                    let title = isToday && context.streak > 0 ? "Day \(context.streak + 1) is waiting" : "Before the day ends"
                    result.append(request(id: "saver.\(DayKey.today(day))", title: title,
                                          body: saverLines[dayIndex % saverLines.count], at: saver))
                }
            }
        }
        return result
    }

    static func anchorTime(on day: Date, context: Context) -> Date? {
        let calendar = Calendar.current
        let prayers = PrayerCalculator.times(on: day, settings: context.prayerSettings)
        switch context.settings.anchor {
        case .afterFajr:
            if let fajr = prayers.first(where: { $0.salah == .fajr }) { return fajr.date.addingTimeInterval(20 * 60) }
            return calendar.date(bySettingHour: fallbackFajr.hour, minute: fallbackFajr.minute, second: 0, of: day)
        case .afterIsha:
            if let isha = prayers.first(where: { $0.salah == .isha }) { return isha.date.addingTimeInterval(30 * 60) }
            return calendar.date(bySettingHour: fallbackIsha.hour, minute: fallbackIsha.minute, second: 0, of: day)
        case .custom:
            return calendar.date(bySettingHour: context.settings.hour, minute: context.settings.minute, second: 0, of: day)
        }
    }

    /// Removes today's reminders once today is read (called right after a reading).
    static func cancelToday(now: Date = Date()) {
        let key = DayKey.today(now)
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["\(prefix)anchor.\(key)", "\(prefix)saver.\(key)"])
    }

    static let kahfHour = 10
    static let kahfLine = "Whoever reads Al-Kahf on Friday, light shines for them between the two Fridays. · al-Hakim"

    private static func request(id: String, title: String, body: String, at date: Date,
                                route: String = ReadReminder.readerRoute) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = [ReadReminder.routeKey: route]
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return UNNotificationRequest(identifier: prefix + id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
    }

    // Gentle copy only: no guilt, nothing about Allah being disappointed.

    static let anchorLines = [
        "One ayah before the scroll",
        "A quiet minute for your heart",
        "Today's ayah is ready for you",
        "Start with the words that matter most",
        "A little, every day, is beloved",
        "Your daily ayah is waiting, whenever you're ready",
        "Pause. Read. Breathe",
        "Make the first thing you read today the Quran",
        "A minute with the Quran, then the rest of your day",
        "Small and steady: today's reading",
        "Hearts find rest in the remembrance of Allah",
        "Read, and let one ayah stay with you today",
        "Your reading is ready, about a minute",
        "Before the feed, a few ayat",
        "Come back to the Quran for a moment"
    ]

    static let saverLines = [
        "One ayah keeps your streak going.",
        "There's still time for today's reading.",
        "A minute before bed is enough.",
        "End the day with a few ayat.",
        "Your streak is safe with one short reading.",
        "Close the day with the Quran.",
        "Just one portion, whenever you're ready.",
        "A few ayat before you sleep.",
        "Today isn't over yet. A minute is enough.",
        "Small deeds done consistently are beloved. One ayah tonight?",
        "Your daily reading is still waiting.",
        "Wind down with today's ayah.",
        "Keep today in your streak with one short reading.",
        "A calm minute with the Quran before sleep.",
        "Finish today with something that lasts."
    ]
}
