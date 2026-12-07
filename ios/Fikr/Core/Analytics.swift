import Foundation
import TelemetryDeck

/// Anonymous usage counts (TelemetryDeck: no IDFA, no IP stored, user IDs hashed on the device).
/// Signals carry only coarse numbers and names, never Quran text, reflections or anything typed.
/// Nothing is sent when the app ID is empty or the user has turned it off in Settings.
enum Analytics {
    private static let enabledKey = "analyticsEnabled"
    private static var started = false

    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: enabledKey)
            if newValue { start() }
        }
    }

    static var appID: String {
        (Bundle.main.object(forInfoDictionaryKey: "TelemetryDeckAppID") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }

    static func start() {
        guard !started, isEnabled, !appID.isEmpty else { return }
        TelemetryDeck.initialize(config: .init(appID: appID))
        started = true
    }

    static func signal(_ name: String, _ parameters: [String: String] = [:]) {
        guard started, isEnabled else { return }
        TelemetryDeck.signal(name, parameters: parameters)
    }

    /// Streak lengths in buckets, so no exact history is sent.
    static func bucket(_ days: Int) -> String {
        switch days {
        case 0: return "0"
        case 1...2: return "1-2"
        case 3...6: return "3-6"
        case 7...13: return "7-13"
        case 14...29: return "14-29"
        case 30...99: return "30-99"
        default: return "100+"
        }
    }
}
