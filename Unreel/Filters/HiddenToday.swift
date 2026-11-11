import Foundation
import Observation
import UIKit

// v1 addition (owner, 2026-11-09): the Unreel tab's "Hidden today", how many Reels and suggested posts
// Unreel hid in Home's feed today (FilterScript.js's recordFeedPosts sends each with its post id).
// Today's counts and ids live in the App Group under the local date; nothing leaves the device.
@MainActor
@Observable
final class HiddenToday {
    static let shared = HiddenToday()

    private static let key = "hiddenToday"

    private(set) var counts: HiddenDay
    @ObservationIgnored private var timeChanges: NSObjectProtocol?

    private static var today: String {
        HiddenDay.key(for: .now, calendar: .current)
    }

    private init() {
        let stored = Penalty.defaults?.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(HiddenDay.self, from: $0) }
        counts = stored ?? HiddenDay(day: Self.today)
        startNewDayIfNeeded()
        // Midnight, or the date changed in Settings; delivered on return when Unreel was suspended.
        timeChanges = NotificationCenter.default.addObserver(forName: UIApplication.significantTimeChangeNotification,
                                                             object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.startNewDayIfNeeded()
            }
        }
    }

    func record(_ kind: HiddenDay.Kind, id: String) {
        startNewDayIfNeeded()
        guard counts.record(kind, id: id, today: Self.today) else { return }
        save()
        HomeLog.write("hidden today: \(kind.rawValue) \(id) counted, now \(counts.reels) Reel(s) and \(counts.suggested) suggested")
    }

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift). Debug builds only: TestFlight archives
    // Release, so testers never get it. Today's counts in memory (nothing is saved); nil puts the real
    // counts back.
    @ObservationIgnored private var beforeSnapshot: HiddenDay?

    func setForSnapshots(_ snapshot: HiddenDay?) {
        if let snapshot {
            if beforeSnapshot == nil {
                beforeSnapshot = counts
            }
            counts = snapshot
        } else if let beforeSnapshot {
            counts = beforeSnapshot
            self.beforeSnapshot = nil
        }
    }
    #endif

    private func startNewDayIfNeeded() {
        let today = Self.today
        guard counts.day != today else { return }
        HomeLog.write("hidden today: new day \(today) (\(counts.day): \(counts.reels) Reel(s), \(counts.suggested) suggested)")
        counts = HiddenDay(day: today)
        save()
    }

    private func save() {
        Penalty.defaults?.set(try? JSONEncoder().encode(counts), forKey: Self.key)
    }
}
