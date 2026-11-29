import DeviceActivity
import ManagedSettings
import Foundation

/// Runs in the background (even when Tadabbur is closed) and puts the pause back on:
/// - at the start of every day (both modes)
/// - when a Gentle-mode unlock window ends
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        if activity == .daily {
            ShieldController.applyShields()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == .unlockWindow {
            ShieldController.applyShields()
        }
    }
}
