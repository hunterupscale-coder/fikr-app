import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

extension ManagedSettingsStore.Name {
    /// One named store shared by the app and the monitor extension.
    static let fikr = Self("fikr")
}

extension DeviceActivityName {
    /// Repeats every day: at the start of each day the pause is switched back on.
    static let daily = Self("fikr.daily")
    /// A one-off window after a reflection in Gentle mode; when it ends the pause returns.
    static let unlockWindow = Self("fikr.unlockWindow")
}

/// Turns the pause (Apple calls it a "shield") on and off for the user's chosen apps.
enum ShieldController {
    static var store: ManagedSettingsStore { ManagedSettingsStore(named: .fikr) }

    static func applyShields(_ selection: FamilyActivitySelection = SharedStore.shared.selection) {
        let store = self.store

        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens

        if selection.categoryTokens.isEmpty {
            store.shield.applicationCategories = nil
            store.shield.webDomainCategories = nil
        } else {
            store.shield.applicationCategories = .specific(selection.categoryTokens)
            store.shield.webDomainCategories = .specific(selection.categoryTokens)
        }
    }

    static func removeShields() {
        store.clearAllSettings()
    }

    /// The pause state outside special windows: paused during a prayer time; in Firm mode open
    /// once today's reading is done; otherwise paused.
    static func restoreNormalState() {
        let shared = SharedStore.shared
        if shared.activePrayer != nil {
            applyShields()
        } else if shared.mode == .firm && shared.isTodayCompleted {
            removeShields()
        } else {
            applyShields()
        }
    }
}

/// Schedules Screen Time monitoring so the pause comes back on its own, even if the app is closed.
enum PauseScheduler {
    private static let center = DeviceActivityCenter()

    /// Starts the repeating daily schedule (midnight to 23:59). Safe to call repeatedly.
    static func startDailySchedule() throws {
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0, second: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
            repeats: true
        )
        center.stopMonitoring([.daily])
        try center.startMonitoring(.daily, during: schedule)
    }

    /// Opens the chosen apps for `minutes`, then the monitor extension re-applies the pause.
    static func startUnlockWindow(minutes: Int) throws {
        let calendar = Calendar.current
        let start = Date()
        let end = start.addingTimeInterval(TimeInterval(max(15, minutes) * 60))
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]

        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: start),
            intervalEnd: calendar.dateComponents(parts, from: end),
            repeats: false
        )
        center.stopMonitoring([.unlockWindow])
        try center.startMonitoring(.unlockWindow, during: schedule)
    }

    static func stopAll() {
        center.stopMonitoring()
    }
}
