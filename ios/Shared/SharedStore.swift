import Foundation
import FamilyControls

/// Shared App Group identifier. Must match the entitlements of the app and all extensions.
enum AppGroup {
    static let id = "group.com.fikrapp.app"
}

/// How strict the daily pause is.
enum GateMode: String, Codable, CaseIterable, Identifiable {
    /// A pause with an ayah on every open; after reading, apps open for a short window.
    case gentle
    /// Apps stay paused until today's portion has been read; then open for the rest of the day.
    case firm

    var id: String { rawValue }
    var title: String { self == .gentle ? "Gentle" : "Firm" }
    var summary: String {
        switch self {
        case .gentle: return "A pause with an ayah every time you open a chosen app. Continue whenever you are ready."
        case .firm: return "Apps stay paused until you have read and reflected on today's portion."
        }
    }
}

/// Settings shared between the app and its Screen Time extensions (via the App Group).
/// Everything stays on the device. Nothing here is ever sent to a server.
final class SharedStore {
    static let shared = SharedStore()

    let defaults: UserDefaults

    private init() {
        defaults = UserDefaults(suiteName: AppGroup.id) ?? .standard
    }

    private enum Key {
        static let selection = "selection"
        static let mode = "mode"
        static let todayReference = "todayReference"
        static let completedDays = "completedDays"
        static let unlockMinutes = "unlockMinutes"
    }

    /// The apps, categories and websites the user chose to pause.
    var selection: FamilyActivitySelection {
        get {
            guard let data = defaults.data(forKey: Key.selection),
                  let value = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
            else { return FamilyActivitySelection() }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.selection)
            }
        }
    }

    var mode: GateMode {
        get { GateMode(rawValue: defaults.string(forKey: Key.mode) ?? "") ?? .gentle }
        set { defaults.set(newValue.rawValue, forKey: Key.mode) }
    }

    /// Shown on the shield, e.g. "Ar-Ra'd 13:28". The shield can only render plain system text.
    var todayReference: String {
        get { defaults.string(forKey: Key.todayReference) ?? "Today's ayah" }
        set { defaults.set(newValue, forKey: Key.todayReference) }
    }

    /// Minutes apps stay open after a reflection in Gentle mode (Apple's minimum schedule is 15).
    var unlockMinutes: Int {
        get {
            let value = defaults.integer(forKey: Key.unlockMinutes)
            return value == 0 ? 15 : max(15, value)
        }
        set { defaults.set(max(15, newValue), forKey: Key.unlockMinutes) }
    }

    /// Days (yyyy-MM-dd) on which the user completed a reflection.
    var completedDays: Set<String> {
        get { Set(defaults.stringArray(forKey: Key.completedDays) ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: Key.completedDays) }
    }

    var isTodayCompleted: Bool { completedDays.contains(DayKey.today()) }

    func markTodayCompleted() {
        var days = completedDays
        days.insert(DayKey.today())
        completedDays = days
    }
}

enum DayKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func today(_ date: Date = Date()) -> String { formatter.string(from: date) }

    static func date(from key: String) -> Date? { formatter.date(from: key) }
}

// MARK: - Pause state and diagnostics (shared with the extensions)

extension SharedStore {
    private enum PauseKey {
        static let unlockUntil = "unlockUntil"
        static let scheduledWakes = "scheduledWakes"
        static let events = "pauseEvents"
        static let errors = "pauseErrors"
    }

    /// Gentle mode: the chosen apps stay open until this moment after a reflection.
    var unlockUntil: Date? {
        get { defaults.object(forKey: PauseKey.unlockUntil) as? Date }
        set { defaults.set(newValue, forKey: PauseKey.unlockUntil) }
    }

    /// The exact moments the monitor extension is scheduled to wake up.
    var scheduledWakes: [Date] {
        get { (defaults.array(forKey: PauseKey.scheduledWakes) as? [Date]) ?? [] }
        set { defaults.set(newValue, forKey: PauseKey.scheduledWakes) }
    }

    /// Recent pause decisions, newest first (shown in Settings › Pause diagnostics).
    var pauseEvents: [String] { defaults.stringArray(forKey: PauseKey.events) ?? [] }
    var pauseErrors: [String] { defaults.stringArray(forKey: PauseKey.errors) ?? [] }

    func recordEvent(_ text: String, at date: Date = Date()) {
        let line = "\(date.formatted(date: .abbreviated, time: .standard))  \(text)"
        defaults.set(Array(([line] + pauseEvents).prefix(30)), forKey: PauseKey.events)
    }

    func recordError(_ text: String, at date: Date = Date()) {
        let line = "\(date.formatted(date: .abbreviated, time: .standard))  \(text)"
        defaults.set(Array(([line] + pauseErrors).prefix(15)), forKey: PauseKey.errors)
    }
}
