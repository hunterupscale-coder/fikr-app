import DeviceActivity
import ManagedSettings
import Foundation

/// Runs in the background, even when Fikr is closed. Every callback simply re-applies the one
/// pause rule (PauseEngine). At midnight it also recalculates prayer windows and wake-ups.
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        if activity == .daily {
            PrayerScheduler.refresh()
            PauseEngine.apply(reason: "Midnight refresh")
        } else {
            PauseEngine.apply(reason: "Wake-up")
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == .daily {
            PauseEngine.apply(reason: "Day ended")
        }
    }
}
