import SwiftUI
import UserNotifications

@main
struct FikrApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    @StateObject private var store = StoreManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(store)
                .onOpenURL { model.handle(url: $0) }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Analytics.start()
        return true
    }

    /// Tapping the "Today's ayah is ready" notification (posted by the shield) opens the reader.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let route = response.notification.request.content.userInfo[ReadReminder.routeKey] as? String
        if route == ReadReminder.readerRoute {
            PendingRoute.requestReader()
            NotificationCenter.default.post(name: .fikrOpenReader, object: nil)
        } else if route == ReadReminder.kahfRoute {
            PendingRoute.requestKahf()
            NotificationCenter.default.post(name: .fikrOpenReader, object: nil)
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
