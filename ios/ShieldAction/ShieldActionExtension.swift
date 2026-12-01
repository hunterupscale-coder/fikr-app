import ManagedSettings
import Foundation

/// Handles the two buttons on the pause screen.
final class ShieldActionExtension: ShieldActionDelegate {

    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler)
    }

    private func respond(to action: ShieldAction, _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            if let window = SharedStore.shared.activePrayerWindow() {
                // "I've prayed": end this prayer's pause, then the normal rule decides.
                SharedStore.shared.markPrayed(window)
                PauseEngine.apply(reason: "I've prayed (\(window.salah.title))")
                completionHandler(.defer)
            } else {
                // Shields cannot open our app directly; a notification deep-links into the reader.
                ReadReminder.postNow()
                completionHandler(.close)
            }
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }
}
