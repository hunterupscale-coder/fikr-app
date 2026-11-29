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

/// Schedules one daily Screen Time window per enabled prayer. Times shift by a minute or two
/// each day, so the monitor extension reschedules every midnight and the app on every launch.
enum PrayerScheduler {
    static func reschedule(settings: PrayerSettings = SharedStore.shared.prayerSettings, now: Date = Date()) {
        let center = DeviceActivityCenter()
        center.stopMonitoring(Salah.allCases.map(\.activityName))
        guard settings.isEnabled, settings.hasLocation else {
            SharedStore.shared.activePrayer = nil
            return
        }

        let calendar = Calendar.current
        let window = max(15, settings.windowMinutes)

        for prayer in PrayerCalculator.times(on: now, settings: settings) where settings.prayers.contains(prayer.salah) {
            var start = prayer.date
            var end = start.addingTimeInterval(TimeInterval(window * 60))

            // Keep the window inside one day (a repeating schedule can't cross midnight).
            if let endOfDay = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: start), end > endOfDay {
                end = endOfDay
                start = min(start, end.addingTimeInterval(-15 * 60))
            }

            let schedule = DeviceActivitySchedule(
                intervalStart: calendar.dateComponents([.hour, .minute], from: start),
                intervalEnd: calendar.dateComponents([.hour, .minute], from: end),
                repeats: true
            )
            try? center.startMonitoring(prayer.salah.activityName, during: schedule)
        }
    }
}
