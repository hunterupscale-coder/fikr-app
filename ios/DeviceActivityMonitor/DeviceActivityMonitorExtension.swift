import DeviceActivity
import ManagedSettings
import Foundation

/// Runs in the background (even when Fikr is closed):
/// - at the start of every day: re-applies the pause and recalculates today's prayer times
/// - when a Gentle-mode unlock window ends: re-applies the pause
/// - at each prayer time: pauses apps for the prayer window, then restores the normal state
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)

        if activity == .daily {
            SharedStore.shared.activePrayer = nil
            ShieldController.restoreNormalState()
            PrayerScheduler.reschedule()
        } else if let salah = Salah(activity: activity), !SharedStore.shared.hasPrayed(salah) {
            SharedStore.shared.activePrayer = salah
            ShieldController.applyShields()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)

        if activity == .unlockWindow {
            ShieldController.applyShields()
        } else if let salah = Salah(activity: activity) {
            if SharedStore.shared.activePrayer == salah {
                SharedStore.shared.activePrayer = nil
            }
            ShieldController.restoreNormalState()
        }
    }
}
