import Foundation
import Observation
import UIKit
import UserNotifications

// v1 addition (owner, 2026-11-09): "Post in Instagram" in the Unreel tab, a PostWindow in the real
// Instagram app. iOS 26+ only: there the Open Unreel action can stay in the background, so it doesn't
// bring Unreel forward during a window (Instagram → Unreel → Instagram would loop); before iOS 26 it
// always opens Unreel. A notification 1 minute before the end; nothing at the end itself, the next
// Instagram open goes to Unreel again.
@MainActor
@Observable
final class PostMode {
    static let shared = PostMode()

    private static let warningID = "postWindowEnding"
    private static let warningLead: TimeInterval = 60

    private(set) var window: PostWindow
    // While a window is open (a timer at its end turns it off) and how many are left today; refreshed on
    // a start and an end, on every foreground and at midnight.
    private(set) var isOpen = false
    private(set) var leftToday = PostWindow.perDay
    @ObservationIgnored private var endTimer: Task<Void, Never>?
    @ObservationIgnored private var timeChanges: NSObjectProtocol?

    static var isAvailable: Bool {
        if #available(iOS 26.0, *) {
            return true
        }
        return false
    }

    var remaining: TimeInterval? {
        window.remaining(atUptime: PostWindow.uptime)
    }

    // The server's date when known, so a clock set forward doesn't give more windows.
    private static var today: Date {
        TrustedClock.shared.reading.server ?? .now
    }

    private init() {
        window = PostWindow.load()
        refresh()
        timeChanges = NotificationCenter.default.addObserver(forName: UIApplication.significantTimeChangeNotification,
                                                             object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
            }
        }
    }

    func refresh() {
        let timeLeft = remaining
        if (timeLeft != nil) != isOpen {
            isOpen = timeLeft != nil
        }
        let left = max(0, PostWindow.perDay - window.used(on: Self.today, calendar: .current))
        if left != leftToday {
            leftToday = left
        }
        endTimer?.cancel()
        guard let timeLeft else { return }
        endTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeLeft))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    // Counted before Instagram opens; not counted if it can't open.
    func start() async {
        let previous = window
        guard window.start(day: Self.today, now: .now, uptime: PostWindow.uptime, calendar: .current) else {
            HomeLog.write("post window: not started (\(isOpen ? "one is open" : "none left today"))")
            return
        }
        window.save()
        refresh()
        HomeLog.write("post window: started, ends \(window.endsAt.formatted(.dateTime.hour().minute().second())), \(leftToday) left today")
        await scheduleWarning()
        guard await UIApplication.shared.open(URL(string: "instagram://")!) else {
            window = previous
            window.save()
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.warningID])
            refresh()
            HomeLog.write("post window: Instagram didn't open, not counted")
            return
        }
    }

    func end() {
        guard let timeLeft = remaining else { return }
        window.end(now: .now, uptime: PostWindow.uptime)
        window.save()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.warningID])
        refresh()
        HomeLog.write("post window: ended early (End now, \(Int(timeLeft)) s left)")
    }

    private func scheduleWarning() async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "1 minute left in Instagram",
                               comment: "Notification 1 minute before the 15 minutes in the real Instagram app end: title.")
        content.body = String(localized: "After that, Unreel opens instead of Instagram again.",
                              comment: "Notification 1 minute before the 15 minutes in the real Instagram app end: text. Opening Instagram then brings the user to Unreel.")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: PostWindow.duration - Self.warningLead, repeats: false)
        do {
            try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.warningID, content: content, trigger: trigger))
            HomeLog.write("post window: 1-minute warning scheduled")
        } catch {
            HomeLog.write("post window: 1-minute warning failed: \(error)")
        }
    }
}
