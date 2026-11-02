import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

// Phase 4b, shared by the app and its extensions: the penalty for using the real Instagram.
//
// The redirect itself puts Instagram in the foreground for 0.4–2 s each time (1–3 min a day at 100
// redirects), so a daily threshold would catch it. Instead the monitor watches how fast Instagram's
// foreground time grows: one event per minute of it today ("minute marks"), and a shield when a mark
// comes less than 5 minutes after the mark 2 below it, i.e. 2 minutes of Instagram within 5 minutes.
// Redirects can't do that (60 of them at 2 s within 5 minutes); real use does it after 2–3 minutes.
enum Penalty {
    static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    // Named stores are shared between the app and its extensions.
    static let store = ManagedSettingsStore(named: .init("penalty"))
    static let activity = DeviceActivityName("instagramUse")
    static let schedule = DeviceActivitySchedule(
        intervalStart: DateComponents(hour: 0, minute: 0),
        intervalEnd: DateComponents(hour: 23, minute: 59),
        repeats: true
    )
    // Marks for up to 30 minutes of Instagram a day; the redirects use 1–3 of them.
    static let markCount = 30
    static let burstMinutes = 2
    static let burstWindow: TimeInterval = 5 * 60
    // Also the log's description of the setup; a change restarts monitoring.
    static let setup = "minute marks 1–\(markCount) a day, shield at \(burstMinutes) min within \(Int(burstWindow / 60)) min"

    static let selectionKey = "protectionSelection"
    static let setupKey = "monitorSetup"
    static let startedAtKey = "monitorStartedAt"
    private static let marksKey = "monitorMarks"
    private static let lastEventKey = "monitorLastEvent"
    private static let logKey = "monitorLog"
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

    // Returns the number of apps shielded (the selected Instagram app).
    @discardableResult
    static func shield() -> Int {
        let tokens = selection?.applicationTokens ?? []
        store.shield.applications = tokens.isEmpty ? nil : tokens
        return tokens.count
    }

    static func lift() {
        store.shield.applications = nil
    }

    static func clearMarks() {
        defaults?.removeObject(forKey: marksKey)
    }

    // The monitor's rule (runs in UnreelMonitor). Marks in the first minute after monitoring
    // (re)started are only recorded: thresholds already passed can fire at once then.
    static func reached(minute: Int, at now: Date = Date()) {
        var marks = defaults?.dictionary(forKey: marksKey) as? [String: Double] ?? [:]
        let earlier = marks[String(minute - burstMinutes)].map { Date(timeIntervalSince1970: $0) }
        marks[String(minute)] = now.timeIntervalSince1970
        defaults?.set(marks, forKey: marksKey)
        let lastEvent: [String: Any] = ["minute": minute, "time": now.timeIntervalSince1970]
        defaults?.set(lastEvent, forKey: lastEventKey)

        let line = "monitor: \(minute) min of Instagram today"
        let gap = earlier.map { Int(now.timeIntervalSince($0)) }
        let startedAt = defaults?.double(forKey: startedAtKey) ?? 0
        if now.timeIntervalSince1970 - startedAt < 60 {
            log(line + " (only recorded: monitoring just started)")
        } else if let gap, TimeInterval(gap) <= burstWindow {
            let count = shield()
            log(line + ", \(burstMinutes) min in \(gap) s → shielded (\(count) app(s))")
        } else {
            log(line + (gap.map { ", \(burstMinutes) min in \($0 / 60) min" } ?? ""))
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
