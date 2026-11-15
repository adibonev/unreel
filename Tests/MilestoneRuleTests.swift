import Foundation
import Testing
@testable import Unreel

// D5 (owner, 2026-11-15): the milestones' seen-once rule. Days in a fixed calendar (UTC), so the tests
// don't depend on the machine's time zone.
struct MilestoneRuleTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    // The streak started at noon on 1 Nov 2026; day n is 1 Nov + (n - 1) days.
    private var start: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
    }

    private func day(_ n: Int) -> LocalDay {
        LocalDay(calendar.date(byAdding: .day, value: n - 1, to: start)!, calendar: calendar)
    }

    private func due(_ streakDays: Int, record: MilestoneRule.Record?, isOn: Bool = true, isStopPending: Bool = false,
                     streakStart: Date? = nil) -> Int? {
        MilestoneRule.due(streakDays: streakDays, streakStart: streakStart ?? start, isOn: isOn,
                          isStopPending: isStopPending, record: record)
    }

    @Test func dueOnDaySevenFirstOpen() {
        #expect(due(6, record: nil) == nil)
        #expect(due(7, record: nil) == 7)
        // Opened for the first time on day 9: still due.
        #expect(due(9, record: nil) == 7)
    }

    @Test func notAgainTheSameDayAfterShown() {
        let record = MilestoneRule.recording(7, on: day(7), streakStart: start, record: nil)
        #expect(due(7, record: record) == nil)
        #expect(due(8, record: record) == nil)
        #expect(MilestoneRule.glows(today: day(7), streakStart: start, isOn: true, isStopPending: false, record: record))
    }

    @Test func glowGoneTheNextDay() {
        let record = MilestoneRule.recording(7, on: day(7), streakStart: start, record: nil)
        #expect(!MilestoneRule.glows(today: day(8), streakStart: start, isOn: true, isStopPending: false, record: record))
        // Shown late (first open on day 9): the glow is on day 9, not day 7.
        let late = MilestoneRule.recording(7, on: day(9), streakStart: start, record: nil)
        #expect(MilestoneRule.glows(today: day(9), streakStart: start, isOn: true, isStopPending: false, record: late))
        #expect(!MilestoneRule.glows(today: day(10), streakStart: start, isOn: true, isStopPending: false, record: late))
    }

    @Test func resetWithTheStreak() {
        let record = MilestoneRule.recording(7, on: day(7), streakStart: start, record: nil)
        // No streak: nothing due, no glow.
        #expect(MilestoneRule.due(streakDays: 0, streakStart: nil, isOn: true, isStopPending: false, record: record) == nil)
        #expect(!MilestoneRule.glows(today: day(7), streakStart: nil, isOn: true, isStopPending: false, record: record))
        // A new streak (another start): the old record no longer counts.
        let newStart = calendar.date(byAdding: .day, value: 20, to: start)!
        #expect(due(7, record: record, streakStart: newStart) == 7)
        #expect(MilestoneRule.shown(in: record, streakStart: newStart).isEmpty)
        // Recording in the new streak starts a new record.
        let fresh = MilestoneRule.recording(7, on: day(27), streakStart: newStart, record: record)
        #expect(fresh.streakStart == newStart)
        #expect(fresh.shown == [7: day(27)])
    }

    @Test func onlyTheHighestWhenSeveralAreDue() {
        #expect(due(35, record: nil) == 30)
        let record = MilestoneRule.recording(30, on: day(35), streakStart: start, record: nil)
        // The lower one counts as shown with it, so it never shows later.
        #expect(record.shown[7] == day(35))
        #expect(due(35, record: record) == nil)
        #expect(due(99, record: record) == nil)
        #expect(due(100, record: record) == 100)
        #expect(due(150, record: nil) == 100)
    }

    @Test func notDuringAPendingStopOrWithProtectionOff() {
        #expect(due(7, record: nil, isStopPending: true) == nil)
        #expect(due(7, record: nil, isOn: false) == nil)
        let record = MilestoneRule.recording(7, on: day(7), streakStart: start, record: nil)
        #expect(!MilestoneRule.glows(today: day(7), streakStart: start, isOn: true, isStopPending: true, record: record))
        #expect(!MilestoneRule.glows(today: day(7), streakStart: start, isOn: false, isStopPending: false, record: record))
    }

    // The record survives the trip through the app's defaults (JSON).
    @Test func recordRoundTrip() throws {
        let record = MilestoneRule.recording(30, on: day(30), streakStart: start, record: nil)
        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(MilestoneRule.Record.self, from: data)
        #expect(decoded == record)
        #expect(due(30, record: decoded) == nil)
    }
}
