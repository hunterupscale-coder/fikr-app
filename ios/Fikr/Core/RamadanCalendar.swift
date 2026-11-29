import Foundation

/// Where we are relative to Ramadan, from Apple's Umm al-Qura Hijri calendar.
/// Moon sighting differs by country, so the user can shift the Hijri date by ±2 days.
struct RamadanStatus: Equatable {
    /// Day of Ramadan (1–30), or nil outside Ramadan.
    let day: Int?
    /// Days until 1 Ramadan when outside Ramadan.
    let daysUntil: Int?
    /// Approximate first day of the next (or current) Ramadan, in the Gregorian calendar.
    let startDate: Date?

    var isRamadan: Bool { day != nil }
    var isLastTenNights: Bool { (day ?? 0) >= 21 }
}

enum RamadanCalendar {
    static func status(on date: Date = Date(), hijriOffset: Int = 0) -> RamadanStatus {
        let hijri = Calendar(identifier: .islamicUmmAlQura)
        let gregorian = Calendar.current
        let shifted = gregorian.date(byAdding: .day, value: hijriOffset, to: date) ?? date
        let parts = hijri.dateComponents([.year, .month, .day], from: shifted)
        guard let year = parts.year, let month = parts.month, let day = parts.day else {
            return RamadanStatus(day: nil, daysUntil: nil, startDate: nil)
        }

        let startYear = month > 9 ? year + 1 : year
        let start = hijri.date(from: DateComponents(year: startYear, month: 9, day: 1))
            .flatMap { gregorian.date(byAdding: .day, value: -hijriOffset, to: $0) }

        if month == 9 {
            return RamadanStatus(day: day, daysUntil: nil, startDate: start)
        }
        let days = start.map {
            gregorian.dateComponents([.day], from: gregorian.startOfDay(for: date), to: gregorian.startOfDay(for: $0)).day ?? 0
        }
        return RamadanStatus(day: nil, daysUntil: days, startDate: start)
    }
}

/// Whether Ramadan mode follows the calendar or is forced on/off.
enum RamadanModeSetting: String, CaseIterable, Identifiable {
    case automatic, on, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .on: return "Always on"
        case .off: return "Off"
        }
    }
}
