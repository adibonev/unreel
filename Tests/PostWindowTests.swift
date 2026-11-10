import Foundation
import Testing
@testable import Unreel

// Post windows (owner, 2026-11-09): at most 2 a local day, 15 minutes each by continuous uptime, with
// injected dates and uptimes.
struct PostWindowTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Sofia")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    @Test func twiceADay() {
        var window = PostWindow()
        // #expect can't take a mutating call, so each result goes in a local first.
        let first = window.start(day: date(9, 10), now: date(9, 10), uptime: 1_000, calendar: calendar)
        #expect(first)
        // Not while one is open.
        let whileOpen = window.start(day: date(9, 10, 5), now: date(9, 10, 5), uptime: 1_300, calendar: calendar)
        #expect(!whileOpen)
        let second = window.start(day: date(9, 14), now: date(9, 14), uptime: 15_400, calendar: calendar)
        #expect(second)
        #expect(window.used(on: date(9, 23), calendar: calendar) == 2)
        let third = window.start(day: date(9, 20), now: date(9, 20), uptime: 37_000, calendar: calendar)
        #expect(!third)
        // The next day it's 2 again.
        #expect(window.used(on: date(10, 0, 1), calendar: calendar) == 0)
        let nextDay = window.start(day: date(10, 9), now: date(10, 9), uptime: 83_000, calendar: calendar)
        #expect(nextDay)
    }

    @Test func fifteenMinutesByUptime() {
        var window = PostWindow()
        _ = window.start(day: date(9, 10), now: date(9, 10), uptime: 1_000, calendar: calendar)
        #expect(window.remaining(atUptime: 1_000) == PostWindow.duration)
        #expect(window.remaining(atUptime: 1_000 + 600) == 300)
        #expect(window.remaining(atUptime: 1_000 + PostWindow.duration) == nil)
        #expect(window.endsAt == date(9, 10, 15))
    }

    // After a reboot the uptime starts again near 0: the window is over.
    @Test func rebootEndsIt() {
        var window = PostWindow()
        _ = window.start(day: date(9, 10), now: date(9, 10), uptime: 90_000, calendar: calendar)
        #expect(window.remaining(atUptime: 30) == nil)
    }

    // Ending early is free, the window still counts, and the monitor's count starts again at the end.
    @Test func endEarly() {
        var window = PostWindow()
        _ = window.start(day: date(9, 10), now: date(9, 10), uptime: 1_000, calendar: calendar)
        window.end(now: date(9, 10, 4), uptime: 1_240)
        #expect(window.remaining(atUptime: 1_241) == nil)
        #expect(window.endsAt == date(9, 10, 4))
        #expect(window.used(on: date(9, 12), calendar: calendar) == 1)
    }

    @Test func survivesStorage() throws {
        var window = PostWindow()
        _ = window.start(day: date(9, 10), now: date(9, 10), uptime: 1_000, calendar: calendar)
        let stored = try JSONDecoder().decode(PostWindow.self, from: JSONEncoder().encode(window))
        #expect(stored == window)
    }
}
