import Foundation
import Observation

// D4.4 (owner, 2026-11-15): on the first run after onboarding, up to three tips over the real UI, shown
// once: the Unreel tab, the Home feed, Messages. Each has Next, and Skip ends them all. Kept until they're
// done, so a quit in between shows them again from the first; they're in the app's own defaults, so a
// reinstall starts over with onboarding. The debug menu shows them again (until Phase 7).
@MainActor
@Observable
final class CoachMarks {
    enum Mark: Int, CaseIterable {
        case unreelTab
        case feed
        case messages
    }

    static let shared = CoachMarks()

    private static let pendingKey = "coachMarksPending"

    private(set) var current: Mark?

    private init() {
        current = UserDefaults.standard.bool(forKey: Self.pendingKey) ? Mark.allCases.first : nil
    }

    // Onboarding is done, or the debug menu asks: from the first.
    func start() {
        UserDefaults.standard.set(true, forKey: Self.pendingKey)
        current = Mark.allCases.first
        HomeLog.write("coach marks: start")
    }

    func next() {
        guard let current else { return }
        if let next = Mark(rawValue: current.rawValue + 1) {
            self.current = next
            HomeLog.write("coach marks: \(next)")
        } else {
            finish("done")
        }
    }

    func skip() {
        finish("skipped")
    }

    private func finish(_ how: String) {
        current = nil
        UserDefaults.standard.set(false, forKey: Self.pendingKey)
        HomeLog.write("coach marks: \(how)")
    }

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // shows this tip without saving anything.
    func setForSnapshots(_ mark: Mark?) {
        current = mark
    }
    #endif
}
