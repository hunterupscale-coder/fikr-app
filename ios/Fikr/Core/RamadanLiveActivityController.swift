import ActivityKit
import Foundation

/// Starts, updates and ends the Ramadan Live Activity (iftar / suhoor countdown and today's juz).
/// There's no push server, so it's refreshed whenever the app opens and after each reading;
/// the countdown itself runs on the Lock Screen by the system.
enum RamadanLiveActivityController {
    struct Input {
        var isActive: Bool
        var prayerSettings: PrayerSettings
        var day: Int?
        var juz: Int?
        var juzProgress: Double
    }

    static func refresh(_ input: Input, now: Date = Date()) {
        guard #available(iOS 16.2, *) else { return }
        let existing = Activity<RamadanActivityAttributes>.activities
        guard input.isActive, ActivityAuthorizationInfo().areActivitiesEnabled,
              let next = nextFastingTime(settings: input.prayerSettings, now: now) else {
            Task { for activity in existing { await activity.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        let state = RamadanActivityAttributes.ContentState(day: input.day, label: next.label, time: next.time,
                                                          juz: input.juz, juzProgress: input.juzProgress)
        let content = ActivityContent(state: state, staleDate: next.time.addingTimeInterval(30 * 60))
        if let activity = existing.first {
            Task { await activity.update(content) }
            for extra in existing.dropFirst() { Task { await extra.end(nil, dismissalPolicy: .immediate) } }
        } else {
            _ = try? Activity.request(attributes: RamadanActivityAttributes(), content: content, pushType: nil)
        }
    }

    /// Before Fajr: suhoor ends at Fajr. Until Maghrib: iftar. After Maghrib: tomorrow's suhoor.
    static func nextFastingTime(settings: PrayerSettings, now: Date) -> (label: String, time: Date)? {
        guard settings.hasLocation else { return nil }
        let today = PrayerCalculator.times(on: now, settings: settings)
        guard let fajr = today.first(where: { $0.salah == .fajr })?.date,
              let maghrib = today.first(where: { $0.salah == .maghrib })?.date else { return nil }
        if now < fajr { return ("Suhoor ends", fajr) }
        if now < maghrib { return ("Iftar", maghrib) }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let nextFajr = PrayerCalculator.times(on: tomorrow, settings: settings)
                .first(where: { $0.salah == .fajr })?.date else { return nil }
        return ("Suhoor ends", nextFajr)
    }
}
