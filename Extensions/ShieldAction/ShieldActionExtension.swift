import Foundation
import ManagedSettings
import UserNotifications

// Phase 4b: the shield's buttons. "Open Unreel" posts a notification (an extension can't open an
// app; tapping the notification opens Unreel), "Close" closes Instagram.
class ShieldActionExtension: ShieldActionDelegate {
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        guard case .primaryButtonPressed = action else {
            completionHandler(.close)
            return
        }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Open Unreel", comment: "Shield over the real Instagram app: main button, and the title of the notification it sends (tapping it opens Unreel).")
        content.body = String(localized: "Tap to use Instagram in Unreel.", comment: "Notification after the shield's main button: text.")
        let request = UNNotificationRequest(identifier: "openUnreel", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            Penalty.log("shield: Open Unreel → " + (error.map { "notification failed: \($0)" } ?? "notification posted"))
            completionHandler(.close)
        }
    }
}
