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
            if let salah = SharedStore.shared.activePrayer {
                // "I've prayed": end the prayer pause and show whatever the normal state is.
                SharedStore.shared.markPrayed(salah)
                ShieldController.restoreNormalState()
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
