import Foundation

/// An optional target on top of the streak. Reaching it fills the ring on Home;
/// it never decides whether the day counts (one portion always does).
enum DailyGoal: String, CaseIterable, Identifiable {
    case portion, tenAyat, page, halfJuz, juz

    var id: String { rawValue }

    var title: String {
        switch self {
        case .portion: return "One portion"
        case .tenAyat: return "10 ayat"
        case .page: return "A page"
        case .halfJuz: return "Half a juz"
        case .juz: return "A juz"
        }
    }

    var detail: String {
        switch self {
        case .portion: return "Today's ayah, about a minute"
        case .tenAyat: return "A few minutes"
        case .page: return "About 15 ayat, 5 minutes"
        case .halfJuz: return "About 100 ayat, 20 minutes"
        case .juz: return "About 200 ayat, 40 minutes · a khatm a month"
        }
    }

    /// Ayat to read (nil for the portion goal, which counts portions).
    var ayat: Int? {
        switch self {
        case .portion: return nil
        case .tenAyat: return 10
        case .page: return 15
        case .halfJuz: return 100
        case .juz: return 200
        }
    }

    /// 0...1 for a day.
    func progress(_ day: ReadingDay?) -> Double {
        guard let day else { return 0 }
        guard let target = ayat else { return day.portions > 0 ? 1 : 0 }
        return min(1, Double(day.ayat) / Double(target))
    }

    /// "4 of 15 ayat", or "Done".
    func label(_ day: ReadingDay?) -> String {
        if progress(day) >= 1 { return "Goal met" }
        guard let target = ayat else { return "One portion" }
        return "\(day?.ayat ?? 0) of \(target) ayat"
    }
}
