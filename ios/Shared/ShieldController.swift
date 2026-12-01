import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

extension ManagedSettingsStore.Name {
    /// One named store shared by the app and every extension.
    static let fikr = Self("fikr")
}

extension DeviceActivityName {
    /// Repeats every day at midnight: refreshes prayer windows and wake-ups, re-applies the pause.
    static let daily = Self("fikr.daily")
    /// One-off wake-ups at exact moments (prayer start/end, unlock end): "fikr.wake.0" … "fikr.wake.N".
    static let wakePrefix = "fikr.wake."
}

/// Low-level: turns the shield on or off for the user's chosen apps.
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
}

/// The single rule that decides whether the chosen apps are paused right now.
/// Every trigger (app opened, setting changed, reading finished, "I've prayed", any wake-up)
/// just calls `apply`, so the state is always recomputed from facts and can't get stuck.
enum PauseEngine {
    enum State: Equatable {
        case prayer(Salah)
        case unlocked(until: Date)
        case readingDone
        case paused

        var isPaused: Bool {
            switch self {
            case .prayer, .paused: return true
            case .unlocked, .readingDone: return false
            }
        }

        var summary: String {
            switch self {
            case .prayer(let salah): return "Paused for \(salah.title)"
            case .unlocked(let until): return "Open until \(until.formatted(date: .omitted, time: .shortened))"
            case .readingDone: return "Open — today's reading is done (Firm mode)"
            case .paused: return "Paused until you read"
            }
        }
    }

    static func state(at now: Date = Date()) -> State {
        let shared = SharedStore.shared
        // 1. Prayer time beats everything, including an unlock window.
        if let window = shared.activePrayerWindow(at: now) { return .prayer(window.salah) }
        // 2. A Gentle-mode unlock after reading.
        if let until = shared.unlockUntil, now < until { return .unlocked(until: until) }
        // 3. Firm mode: open once today's reading is done.
        if shared.mode == .firm && shared.isTodayCompleted { return .readingDone }
        // 4. Otherwise, paused.
        return .paused
    }

    @discardableResult
    static func apply(reason: String, at now: Date = Date()) -> State {
        let state = state(at: now)
        if state.isPaused { ShieldController.applyShields() } else { ShieldController.removeShields() }
        SharedStore.shared.recordEvent("\(reason) → \(state.summary)", at: now)
        return state
    }
}

/// Registers one-off DeviceActivity wake-ups at exact moments so the monitor extension runs
/// `PauseEngine.apply` exactly when something changes — even if Fikr is closed.
enum WakeScheduler {
    /// iOS allows 20 monitored activities per app; keep headroom for the daily schedule.
    private static let maxWakes = 16
    /// iOS requires every monitored interval to last at least 15 minutes.
    private static let wakeLength: TimeInterval = 16 * 60

    static func reschedule(now: Date = Date()) {
        let center = DeviceActivityCenter()
        let shared = SharedStore.shared

        // Remove previous wake-ups and anything from older versions of the app (kept: daily).
        let stale = center.activities.filter { $0 != .daily }
        if !stale.isEmpty { center.stopMonitoring(stale) }

        // The daily midnight refresh — only (re)start if missing, to avoid re-triggering it.
        if !center.activities.contains(.daily) {
            do {
                try center.startMonitoring(.daily, during: DeviceActivitySchedule(
                    intervalStart: DateComponents(hour: 0, minute: 0),
                    intervalEnd: DateComponents(hour: 23, minute: 59),
                    repeats: true))
            } catch {
                shared.recordError("daily: \(error)")
            }
        }

        // Every future moment at which the pause state can change.
        var moments: [Date] = []
        if shared.prayerSettings.isEnabled {
            for window in shared.prayerWindows {
                moments.append(window.start)
                moments.append(window.end)
            }
        }
        if let until = shared.unlockUntil { moments.append(until) }

        let upcoming = Array(Set(moments.filter { $0 > now.addingTimeInterval(5) }))
            .sorted()
            .prefix(maxWakes)

        let calendar = Calendar.current
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        var scheduled: [Date] = []
        for (index, moment) in upcoming.enumerated() {
            let schedule = DeviceActivitySchedule(
                intervalStart: calendar.dateComponents(parts, from: moment),
                intervalEnd: calendar.dateComponents(parts, from: moment.addingTimeInterval(wakeLength)),
                repeats: false)
            do {
                try center.startMonitoring(DeviceActivityName(DeviceActivityName.wakePrefix + "\(index)"), during: schedule)
                scheduled.append(moment)
            } catch {
                shared.recordError("wake \(moment.formatted(date: .abbreviated, time: .shortened)): \(error)")
            }
        }
        shared.scheduledWakes = scheduled
    }
}
