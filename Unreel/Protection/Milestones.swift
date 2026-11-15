import Foundation
import Observation

// A calendar day on this device (the milestones' "first shown" day).
struct LocalDay: Codable, Hashable {
    let year: Int
    let month: Int
    let day: Int

    init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 0
        month = parts.month ?? 0
        day = parts.day ?? 0
    }
}

// D5 (owner, 2026-11-15): streak milestones at 7, 30 and 100 days protected, seen once. A milestone is due
// on the first open on or after the day the streak reaches it, while protection is on and no stop is
// waiting; if several are due at once (a long absence), only the highest shows and the lower ones count as
// shown. The Unreel tab's glow shows on the day a milestone was first shown, and is gone the next local day.
// The rule itself, without state (MilestoneRuleTests).
enum MilestoneRule {
    static let days = [7, 30, 100]

    // Per milestone, the local day it was first shown, in one streak (the streak's start).
    struct Record: Codable, Equatable {
        var streakStart: Date
        var shown: [Int: LocalDay]
    }

    // What was shown in this streak: nothing once the streak reset (no start, or another one).
    static func shown(in record: Record?, streakStart: Date?) -> [Int: LocalDay] {
        guard let record, let streakStart, abs(record.streakStart.timeIntervalSince(streakStart)) < 1 else { return [:] }
        return record.shown
    }

    // The milestone to show now: the highest reached and not shown in this streak.
    static func due(streakDays: Int, streakStart: Date?, isOn: Bool, isStopPending: Bool, record: Record?) -> Int? {
        guard isOn, !isStopPending, streakStart != nil else { return nil }
        let shown = shown(in: record, streakStart: streakStart)
        return days.filter { $0 <= streakDays && shown[$0] == nil }.max()
    }

    // After `milestone` was shown on `day`: it, and every lower one not shown yet (those never show later).
    static func recording(_ milestone: Int, on day: LocalDay, streakStart: Date, record: Record?) -> Record {
        var shown = shown(in: record, streakStart: streakStart)
        for lower in days where lower <= milestone && shown[lower] == nil {
            shown[lower] = day
        }
        return Record(streakStart: streakStart, shown: shown)
    }

    // The Unreel tab's glow: on the day a milestone was first shown, while protection is on and no stop is
    // waiting (owner, 2026-11-11).
    static func glows(today: LocalDay, streakStart: Date?, isOn: Bool, isStopPending: Bool, record: Record?) -> Bool {
        guard isOn, !isStopPending else { return false }
        return shown(in: record, streakStart: streakStart).values.contains(today)
    }
}

// The milestones' record on this device: in the app's own defaults, so a reinstall clears it with the
// streak. The screens ask it what's due and whether the shield glows today, and tell it when a moment
// appeared.
@MainActor
@Observable
final class Milestones {
    static let shared = Milestones()

    private static let key = "milestonesShown"

    private(set) var record: MilestoneRule.Record?

    private var protection: Protection { .shared }

    private var isStopPending: Bool {
        PendingChanges.shared.isPending(.stopProtection)
    }

    private init() {
        record = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(MilestoneRule.Record.self, from: $0) }
    }

    // The milestone to show on this open, if any (ContentView checks the rest: onboarding, the paywall, a
    // login page).
    func due() -> Int? {
        MilestoneRule.due(streakDays: protection.streakDays, streakStart: protection.protectedSince,
                          isOn: protection.status == .on, isStopPending: isStopPending, record: record)
    }

    func glows(now: Date = .now) -> Bool {
        MilestoneRule.glows(today: LocalDay(now, calendar: .current), streakStart: protection.protectedSince,
                            isOn: protection.status == .on, isStopPending: isStopPending, record: record)
    }

    // The milestone's moment appeared.
    func markShown(_ milestone: Int, now: Date = .now) {
        guard let streakStart = protection.protectedSince else { return }
        record = MilestoneRule.recording(milestone, on: LocalDay(now, calendar: .current), streakStart: streakStart, record: record)
        save()
        HomeLog.write("milestone: \(milestone) days shown")
    }

    private func save() {
        UserDefaults.standard.set(record.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }

    // Debug tool (until Phase 7): every milestone as not seen yet.
    func markAllUnseen() {
        record = nil
        save()
        HomeLog.write("milestone: all unseen (debug)")
    }

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift): this record, without saving it.
    func setForSnapshots(_ record: MilestoneRule.Record?) {
        self.record = record
    }
    #endif
}
