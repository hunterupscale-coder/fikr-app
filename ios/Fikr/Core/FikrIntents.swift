import AppIntents
import Foundation

/// "Read today's ayah": opens Fikr straight into the reader. Works from Siri, Spotlight,
/// the Shortcuts app and personal automations (for example, when the morning alarm stops).
struct ReadTodayIntent: AppIntent {
    static var title: LocalizedStringResource = "Read today's ayah"
    static var description = IntentDescription("Opens Fikr on today's reading.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingRoute.requestReader()
        NotificationCenter.default.post(name: .fikrOpenReader, object: nil)
        return .result()
    }
}

/// "What's my streak": answers without opening the app.
struct StreakIntent: AppIntent {
    static var title: LocalizedStringResource = "What's my Quran streak"
    static var description = IntentDescription("Says how many days in a row you've read with Fikr.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Int> {
        let state = ReadingLog.shared.streak()
        let days = state.current == 1 ? "1 day" : "\(state.current) days"
        let message: String
        if state.current == 0 {
            message = "No streak yet. One ayah today starts it."
        } else if state.isTodayRead {
            message = "\(days) with the Quran, and today is done. Alhamdulillah."
        } else {
            message = "\(days) with the Quran. Today's ayah is still waiting."
        }
        return .result(value: state.current, dialog: IntentDialog(stringLiteral: message))
    }
}

struct FikrShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ReadTodayIntent(),
                    phrases: ["Read today's ayah in \(.applicationName)",
                              "Open today's reading in \(.applicationName)"],
                    shortTitle: "Read today's ayah",
                    systemImageName: "book")
        AppShortcut(intent: StreakIntent(),
                    phrases: ["What's my streak in \(.applicationName)",
                              "How many days have I read in \(.applicationName)"],
                    shortTitle: "My streak",
                    systemImageName: "sun.horizon")
    }
}
