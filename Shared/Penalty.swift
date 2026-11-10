import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
import UserNotifications

// Phase 4b, shared by the app and its extensions: the penalty for using the real Instagram.
//
// The redirect itself puts Instagram in the foreground for 0.4–2 s each time (1–3 min a day at 100
// redirects), so a daily threshold would catch it. Instead the monitor watches how fast Instagram's
// foreground time grows: one event per minute of it today ("minute marks"), and a shield when a mark
// comes at most 5 minutes after the previous one (or after the count started), i.e. 1 minute of
// Instagram within 5 minutes (owner, 2026-11-02). Redirects would need 30 of them at 2 s (150 at
// 0.4 s) within 5 minutes; real use does it after 1–2 minutes.
//
// iOS mutes a shielded app's notifications, so the shield's only job is to make you turn the
// automation back on: its "Open Unreel" action lifts it (and the rule shields again if it's removed
// again). Until then a notification and a banner in Unreel say so.
enum Penalty {
    static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    // Named stores are shared between the app and its extensions.
    static let store = ManagedSettingsStore(named: .init("penalty"))
    static let activity = DeviceActivityName("instagramUse")
    // Diagnostics (build 89): the warning time makes iOS call the extension 30 s before each minute
    // mark, so the log shows whether iOS gets close (build 88: no mark since 2 Nov).
    static let warningTime = DateComponents(second: 30)
    static let schedule = DeviceActivitySchedule(
        intervalStart: DateComponents(hour: 0, minute: 0),
        intervalEnd: DateComponents(hour: 23, minute: 59),
        repeats: true,
        warningTime: warningTime
    )
    // Marks for up to 40 minutes of Instagram a day: two post windows (PostWindow) can use 30, the
    // redirects 1–3. Apple documents no limit on events per activity (build 89: iOS listed all 30).
    static let markCount = 40
    static let window: TimeInterval = 5 * 60
    // Also the log's description of the setup; a change restarts monitoring.
    static let setup = "minute marks 1–\(markCount) a day, shield at 1 min within \(Int(window / 60)) min, warning \(warningTime.second ?? 0) s before"

    static let selectionKey = "protectionSelection"
    static let setupKey = "monitorSetup"
    private static let countStartedAtKey = "monitorCountStartedAt"
    private static let marksKey = "monitorMarks"
    private static let lastEventKey = "monitorLastEvent"
    private static let logKey = "monitorLog"
    private static let intervalStartedAtKey = "monitorIntervalStartedAt"
    private static let markPrefix = "minute-"

    static func eventName(minute: Int) -> DeviceActivityEvent.Name {
        DeviceActivityEvent.Name(markPrefix + String(minute))
    }

    static func minute(of event: DeviceActivityEvent.Name) -> Int? {
        event.rawValue.hasPrefix(markPrefix) ? Int(event.rawValue.dropFirst(markPrefix.count)) : nil
    }

    static var selection: FamilyActivitySelection? {
        defaults?.data(forKey: selectionKey).flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) }
    }

    static var isShielded: Bool {
        store.shield.applications != nil
    }

    // Returns the number of apps shielded (the selected Instagram app). Only the monitor extension
    // waits for the notification (it may end as soon as its callback returns); the app never blocks
    // its main thread on it (build 65: unresponsive taps, then Unreel restarted).
    @discardableResult
    static func shield(waitingForNotification: Bool = false) -> Int {
        let tokens = selection?.applicationTokens ?? []
        store.shield.applications = tokens.isEmpty ? nil : tokens
        if !tokens.isEmpty {
            postBlockedNotification(waiting: waitingForNotification)
        }
        return tokens.count
    }

    // Tapping it opens Unreel. Waiting: for the result, at most 2 s.
    private static func postBlockedNotification(waiting: Bool) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Instagram is blocked", table: "Penalty",
                               comment: "Notification when the real Instagram app gets blocked, and the banner in Unreel while it is: title.")
        content.body = String(localized: "Its notifications are paused. Turn the Unreel automation back on in Shortcuts to get them back.", table: "Penalty",
                              comment: "Notification when the real Instagram app gets blocked, and the banner in Unreel while it is: text. iOS mutes a blocked app's notifications; the block ends when the Unreel automation (in Apple's Shortcuts app, use its name in this language) runs again.")
        let request = UNNotificationRequest(identifier: "instagramBlocked", content: content, trigger: nil)
        let done = DispatchSemaphore(value: 0)
        UNUserNotificationCenter.current().add(request) { error in
            Penalty.log("shield: warning notification " + (error.map { "failed: \($0)" } ?? "posted"))
            done.signal()
        }
        if waiting {
            _ = done.wait(timeout: .now() + 2)
        }
    }

    static func lift() {
        store.shield.applications = nil
    }

    // The count of Instagram's time starts: when the app starts monitoring, and every midnight (the
    // monitor's new interval).
    static func countDidStart(at now: Date = Date()) {
        defaults?.removeObject(forKey: marksKey)
        defaults?.set(now.timeIntervalSince1970, forKey: countStartedAtKey)
    }

    // The monitor's interval started (in UnreelMonitor): when the app starts monitoring, and every
    // midnight. The app's "Screen Time lock" health check reads the time (build 87: on the owner's
    // iPhone it never came after "monitor: started").
    static func intervalDidStart(at now: Date = Date()) {
        countDidStart(at: now)
        defaults?.set(now.timeIntervalSince1970, forKey: intervalStartedAtKey)
        log("monitor: interval started")
    }

    static var intervalStartedAt: Date? {
        (defaults?.object(forKey: intervalStartedAtKey) as? Double).map { Date(timeIntervalSince1970: $0) }
    }

    // The monitor's rule (runs in UnreelMonitor). Marks in the first minute after the count started
    // are only recorded: thresholds already passed can fire at once then (1 min of use can't). During a
    // post window marks are only recorded, and its end is a new count start: from then the rule applies.
    static func reached(minute: Int, at now: Date = Date()) {
        var marks = defaults?.dictionary(forKey: marksKey) as? [String: Double] ?? [:]
        let postWindow = PostWindow.load()
        let postWindowEnd = postWindow.endsAt <= now ? postWindow.endsAt.timeIntervalSince1970 : 0
        let countStartedAt = max(defaults?.double(forKey: countStartedAtKey) ?? 0, postWindowEnd)
        let gap = Int(now.timeIntervalSince1970 - (marks[String(minute - 1)] ?? countStartedAt))
        marks[String(minute)] = now.timeIntervalSince1970
        defaults?.set(marks, forKey: marksKey)
        let lastEvent: [String: Any] = ["minute": minute, "time": now.timeIntervalSince1970]
        defaults?.set(lastEvent, forKey: lastEventKey)

        let line = "monitor: \(minute) min of Instagram today, 1 min in " + (gap < 600 ? "\(gap) s" : "\(gap / 60) min")
        if postWindow.remaining(atUptime: PostWindow.uptime) != nil {
            log("monitor: minute \(minute) during post window, no shield")
        } else if now.timeIntervalSince1970 - countStartedAt < 60 {
            log(line + " (only recorded: the count just started)")
        } else if TimeInterval(gap) <= window {
            log(line + " → shielded (\(shield(waitingForNotification: true)) app(s))")
        } else {
            log(line)
        }
    }

    static var lastEvent: (minute: Int, time: Date)? {
        guard let event = defaults?.dictionary(forKey: lastEventKey),
              let minute = event["minute"] as? Int,
              let time = event["time"] as? Double else { return nil }
        return (minute, Date(timeIntervalSince1970: time))
    }

    // The extensions' lines for Home's URL log; the app reads them when it comes to the foreground.
    static func log(_ line: String) {
        var entries = defaults?.array(forKey: logKey) as? [[String: Any]] ?? []
        entries.append(["time": Date().timeIntervalSince1970, "line": line])
        defaults?.set(Array(entries.suffix(50)), forKey: logKey)
    }

    static func logEntries(after time: TimeInterval) -> [(line: String, time: TimeInterval)] {
        let entries = defaults?.array(forKey: logKey) as? [[String: Any]] ?? []
        return entries.compactMap { entry in
            guard let line = entry["line"] as? String, let entryTime = entry["time"] as? Double, entryTime > time else { return nil }
            return (line: line, time: entryTime)
        }
    }
}
