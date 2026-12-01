import Foundation
import Adhan
import DeviceActivity

struct PrayerTime: Identifiable, Hashable {
    let salah: Salah
    let date: Date
    var id: Salah { salah }
}

/// Calculates prayer times on the device with the Adhan library (MIT). No network, no server.
enum PrayerCalculator {
    static let methods: [(id: String, title: String)] = [
        ("muslimWorldLeague", "Muslim World League"),
        ("northAmerica", "ISNA (North America)"),
        ("moonsightingCommittee", "Moonsighting Committee"),
        ("egyptian", "Egyptian General Authority"),
        ("karachi", "University of Islamic Sciences, Karachi"),
        ("ummAlQura", "Umm al-Qura, Makkah"),
        ("dubai", "Dubai"),
        ("kuwait", "Kuwait"),
        ("qatar", "Qatar"),
        ("singapore", "Singapore"),
        ("turkey", "Diyanet (Turkey)"),
        ("tehran", "Tehran")
    ]

    static func times(on day: Date, settings: PrayerSettings) -> [PrayerTime] {
        guard let lat = settings.latitude, let lon = settings.longitude else { return [] }
        let coordinates = Coordinates(latitude: lat, longitude: lon)
        var params = (CalculationMethod(rawValue: settings.method) ?? .muslimWorldLeague).params
        params.madhab = settings.hanafiAsr ? .hanafi : .shafi
        params.highLatitudeRule = HighLatitudeRule.recommended(for: coordinates)

        let components = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        guard let t = PrayerTimes(coordinates: coordinates, date: components, calculationParameters: params) else { return [] }
        return [
            PrayerTime(salah: .fajr, date: t.fajr),
            PrayerTime(salah: .dhuhr, date: t.dhuhr),
            PrayerTime(salah: .asr, date: t.asr),
            PrayerTime(salah: .maghrib, date: t.maghrib),
            PrayerTime(salah: .isha, date: t.isha)
        ]
    }

    /// The next prayer from `now`, looking into tomorrow after Isha.
    static func next(after now: Date = Date(), settings: PrayerSettings) -> PrayerTime? {
        if let upcoming = times(on: now, settings: settings).first(where: { $0.date > now }) { return upcoming }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) else { return nil }
        return times(on: tomorrow, settings: settings).first
    }
}

/// Computes the prayer windows for today and tomorrow (needs the Adhan library, so it lives in the
/// app and the monitor extension), stores them for every extension, and refreshes the wake-ups.
enum PrayerScheduler {
    static func refresh(settings: PrayerSettings = SharedStore.shared.prayerSettings, now: Date = Date()) {
        let shared = SharedStore.shared
        var windows: [PrayerWindow] = []

        if settings.isEnabled, settings.hasLocation {
            let window = TimeInterval(max(15, settings.windowMinutes) * 60)
            let calendar = Calendar.current
            for dayOffset in 0...1 {
                guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                for prayer in PrayerCalculator.times(on: day, settings: settings)
                where settings.prayers.contains(prayer.salah) {
                    windows.append(PrayerWindow(salah: prayer.salah, start: prayer.date,
                                                end: prayer.date.addingTimeInterval(window)))
                }
            }
        }

        // Keep anything that hasn't ended yet.
        shared.prayerWindows = windows.filter { $0.end > now }.sorted { $0.start < $1.start }
        WakeScheduler.reschedule(now: now)
    }
}
