import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The pause screen iOS shows when the user opens a chosen app.
/// Apple only allows an icon, a title, a subtitle, colours and two buttons here,
/// all in the system font — so the full Arabic ayah is shown inside the app instead.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfiguration(appName: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration(appName: application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfiguration(appName: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration(appName: webDomain.domain)
    }

    private func makeConfiguration(appName: String?) -> ShieldConfiguration {
        let store = SharedStore.shared
        let name = appName ?? "This app"

        if let salah = store.activePrayer {
            return ShieldConfiguration(
                backgroundBlurStyle: .systemThickMaterialDark,
                backgroundColor: Brand.midnight,
                icon: UIImage(systemName: "sun.horizon.fill")?.withTintColor(Brand.gold, renderingMode: .alwaysOriginal),
                title: ShieldConfiguration.Label(text: "It's time for \(salah.title).", color: Brand.cream),
                subtitle: ShieldConfiguration.Label(text: "\(name) will still be there after your salah.", color: Brand.creamSecondary),
                primaryButtonLabel: ShieldConfiguration.Label(text: "I've prayed", color: Brand.midnight),
                primaryButtonBackgroundColor: Brand.gold,
                secondaryButtonLabel: ShieldConfiguration.Label(text: "Not now", color: Brand.cream)
            )
        }

        // The moment of temptation: show the streak, and whether today is already done.
        let streak = ReadingLog.shared.streak()
        let title: String
        let subtitle: String
        let button: String
        if streak.isTodayRead {
            title = streak.current > 0 ? "Day \(streak.current) ✓ · Pause before you scroll." : "Pause before you scroll."
            subtitle = "\(name) will still be there.\nToday's ayah is done. Read another?"
            button = "Read another"
        } else {
            title = streak.current > 0 ? "Day \(streak.current + 1) is waiting." : "Pause before you scroll."
            subtitle = "\(name) will still be there.\nToday: \(store.todayReference)"
            button = "Read today's ayah"
        }

        let icon = UIImage(systemName: "sun.horizon.fill")?
            .withTintColor(Brand.gold, renderingMode: .alwaysOriginal)

        return ShieldConfiguration(
            backgroundBlurStyle: .systemThickMaterialDark,
            backgroundColor: Brand.midnight,
            icon: icon,
            title: ShieldConfiguration.Label(text: title, color: Brand.cream),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: Brand.creamSecondary),
            primaryButtonLabel: ShieldConfiguration.Label(text: button, color: Brand.midnight),
            primaryButtonBackgroundColor: Brand.gold,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Not now", color: Brand.cream)
        )
    }
}
