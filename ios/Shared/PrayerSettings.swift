import Foundation
import DeviceActivity

/// The five daily prayers that can pause apps.
enum Salah: String, CaseIterable, Codable, Identifiable {
    case fajr, dhuhr, asr, maghrib, isha

    var id: String { rawValue }
    var title: String {
        switch self {
        case .fajr: return "Fajr"
        case .dhuhr: return "Dhuhr"
        case .asr: return "Asr"
        case .maghrib: return "Maghrib"
        case .isha: return "Isha"
        }
    }

    var activityName: DeviceActivityName { DeviceActivityName("fikr.prayer.\(rawValue)") }

    init?(activity: DeviceActivityName) {
        let prefix = "fikr.prayer."
        guard activity.rawValue.hasPrefix(prefix) else { return nil }
        self.init(rawValue: String(activity.rawValue.dropFirst(prefix.count)))
    }
}

/// Prayer-time pause settings, shared with the extensions. Location is stored rounded
/// to about 1 km and never leaves the device; prayer times are calculated on the phone.
struct PrayerSettings: Codable, Equatable {
    /// On by default: apps pause at each prayer time once a location is set.
    var isEnabled = true
    var latitude: Double?
    var longitude: Double?
    /// Adhan `CalculationMethod` raw value.
    var method = "muslimWorldLeague"
    var hanafiAsr = false
    /// How long apps stay paused from the start of each prayer time (Apple's minimum is 15).
    var windowMinutes = 20
    var prayers: Set<Salah> = Set(Salah.allCases)

    var hasLocation: Bool { latitude != nil && longitude != nil }
}

/// One prayer's pause window, computed ahead of time (by the app or the monitor extension, which
/// link the prayer-time library) and stored so every extension can read it.
struct PrayerWindow: Codable, Equatable {
    let salah: Salah
    let start: Date
    let end: Date
    /// The calendar day the prayer belongs to (for "I've prayed" marks).
    var dayKey: String { DayKey.today(start) }
}

extension SharedStore {
    private enum PrayerKey {
        static let settings = "prayerSettings"
        static let windows = "prayerWindows"
        static let prayed = "prayedMarks"
    }

    var prayerSettings: PrayerSettings {
        get {
            guard let data = defaults.data(forKey: PrayerKey.settings),
                  let value = try? JSONDecoder().decode(PrayerSettings.self, from: data)
            else { return PrayerSettings() }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: PrayerKey.settings) }
        }
    }

    /// Upcoming prayer windows (today and tomorrow) for the enabled prayers.
    var prayerWindows: [PrayerWindow] {
        get {
            guard let data = defaults.data(forKey: PrayerKey.windows),
                  let value = try? JSONDecoder().decode([PrayerWindow].self, from: data)
            else { return [] }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: PrayerKey.windows) }
        }
    }

    /// The prayer whose window contains `now` and hasn't been marked as prayed. Computed from
    /// stored windows every time — nothing to get stuck.
    func activePrayerWindow(at now: Date = Date()) -> PrayerWindow? {
        guard prayerSettings.isEnabled else { return nil }
        return prayerWindows.first { $0.start <= now && now < $0.end && !hasPrayed($0) }
    }

    var activePrayer: Salah? { activePrayerWindow()?.salah }

    /// "I've prayed": ends this prayer's pause for its window. Kept for two days.
    func markPrayed(_ window: PrayerWindow) {
        let keepFrom = DayKey.today(Date().addingTimeInterval(-36 * 3600))
        var marks = (defaults.stringArray(forKey: PrayerKey.prayed) ?? []).filter { $0 >= keepFrom }
        marks.append("\(window.dayKey)|\(window.salah.rawValue)")
        defaults.set(marks, forKey: PrayerKey.prayed)
    }

    func hasPrayed(_ window: PrayerWindow) -> Bool {
        (defaults.stringArray(forKey: PrayerKey.prayed) ?? []).contains("\(window.dayKey)|\(window.salah.rawValue)")
    }
}
