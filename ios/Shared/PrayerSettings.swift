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
    var isEnabled = false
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

extension SharedStore {
    private enum PrayerKey {
        static let settings = "prayerSettings"
        static let active = "activePrayer"
        static let prayed = "prayedToday"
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

    /// The prayer whose pause is active right now, if any (set by the monitor extension).
    var activePrayer: Salah? {
        get { defaults.string(forKey: PrayerKey.active).flatMap(Salah.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: PrayerKey.active) }
    }

    /// "I've prayed" for today: ends the current prayer pause and stops it re-starting today.
    func markPrayed(_ salah: Salah) {
        var marks = Set(defaults.stringArray(forKey: PrayerKey.prayed) ?? [])
        let today = DayKey.today()
        marks = marks.filter { $0.hasPrefix(today) }   // keep only today's marks
        marks.insert("\(today)|\(salah.rawValue)")
        defaults.set(Array(marks), forKey: PrayerKey.prayed)
        if activePrayer == salah { activePrayer = nil }
    }

    func hasPrayed(_ salah: Salah) -> Bool {
        (defaults.stringArray(forKey: PrayerKey.prayed) ?? []).contains("\(DayKey.today())|\(salah.rawValue)")
    }
}
