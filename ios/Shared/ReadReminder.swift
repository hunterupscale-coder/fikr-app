import Foundation
import UserNotifications

/// Apple does not let a shield button open the app directly, so the shield's
/// "Read today's ayah" button posts a local notification that deep-links into the reader.
enum ReadReminder {
    static let routeKey = "route"
    static let readerRoute = "reader"
    /// Opens Surah Al-Kahf (the Friday reminder).
    static let kahfRoute = "kahf"

    static func postNow() {
        let content = UNMutableNotificationContent()
        content.title = "Today's ayah is ready"
        content.body = "Tap to read \(SharedStore.shared.todayReference) and reflect."
        content.sound = .default
        content.userInfo = [routeKey: readerRoute]

        let request = UNNotificationRequest(
            identifier: "fikr.read.now",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
