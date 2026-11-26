import Foundation
import Observation

// App Review's demo mode (build 132; owner, 2026-11-25). The reviewer can't log in to Instagram (it sends a
// code to the demo account's email), so "Try demo" on onboarding's login step opens a local mock of Unreel:
// Home's feed without Reels and the Unreel tab. "Exit demo" closes it, back on that step.
// Everything here lives in memory for one visit. No web view, no network and nothing saved. Nothing
// server-side can turn it on. The demo PIN is a constant of its own, never PINLock's, so the real PIN, the
// PIN toggles, waiting changes and the streak are never touched.
@MainActor
@Observable
final class DemoMode {
    static let shared = DemoMode()

    static let pin = "1234"
    // An invented streak, so the hero has a number to show.
    static let startingStreak = 12

    private(set) var isOn = false
    private(set) var toggles = PINToggle.onByDefault
    private(set) var isStopped = false
    private(set) var streakDays = DemoMode.startingStreak
    // Less strict changes asked for without the PIN (round 3, 2026-11-26): they wait 48 hours with a
    // countdown and can be cancelled, as in the app. Counted on the device clock, since the demo protects
    // nothing; none of them ever happens within a review.
    private(set) var waiting: [Waiting] = []

    struct Waiting: Identifiable {
        let change: LessStrictChange
        let start: Date

        var id: LessStrictChange { change }
    }

    private init() {}

    // Starts over on every open.
    func open() {
        toggles = PINToggle.onByDefault
        isStopped = false
        streakDays = Self.startingStreak
        waiting = []
        isOn = true
        HomeLog.write("demo: opened")
    }

    func exit() {
        isOn = false
        HomeLog.write("demo: exit")
    }

    // Stricter: free, as in the app.
    func turnOff(_ toggle: PINToggle) {
        toggles.remove(toggle)
    }

    // Less strict: only with the demo PIN. Stopping takes the streak with it, as in the app.
    func allow(_ change: LessStrictChange, pin: String) -> Bool {
        guard pin == Self.pin else {
            HomeLog.write("demo: wrong PIN for \(change.logName)")
            return false
        }
        switch change {
        case .turnOn(let toggle):
            toggles.insert(toggle)
        case .stopProtection:
            isStopped = true
            streakDays = 0
        // The demo has no Remove PIN.
        case .removePIN:
            break
        }
        cancelWaiting(change)
        HomeLog.write("demo: \(change.logName) with the demo PIN")
        return true
    }

    // Without the PIN: the change waits its 48 hours.
    func startWaiting(_ change: LessStrictChange) {
        guard !waiting.contains(where: { $0.change == change }) else { return }
        waiting.append(Waiting(change: change, start: .now))
        HomeLog.write("demo: \(change.logName) waits 48 hours")
    }

    func cancelWaiting(_ change: LessStrictChange) {
        waiting.removeAll { $0.change == change }
    }

    func remaining(_ item: Waiting, at now: Date) -> TimeInterval {
        max(0, PendingChanges.delay - now.timeIntervalSince(item.start))
    }

    // Stricter: free. The streak starts again at day 1.
    func turnBackOn() {
        isStopped = false
        streakDays = 1
    }
}
