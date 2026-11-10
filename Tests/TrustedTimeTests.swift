import Foundation
import Testing
@testable import Unreel

// Phase 5b: the 48 hours with injected clock readings (continuous uptime, server time). The device
// clock is never an input, so setting it forward can't shorten a countdown; a reboot (uptime back
// near 0) or a force-quit (the countdown stored and read back) never lengthens what has elapsed.
struct TrustedCountdownTests {
    private let hours48: TimeInterval = 48 * 60 * 60
    private let serverStart = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func countsUptime() {
        let countdown = TrustedCountdown(duration: hours48, at: ClockReading(uptime: 500, server: nil))
        #expect(countdown.remaining(at: ClockReading(uptime: 500 + 3_600, server: nil)) == hours48 - 3_600)
        #expect(countdown.remaining(at: ClockReading(uptime: 500 + hours48, server: nil)) == 0)
    }

    // Survives a force-quit: stored, read back, it goes on from where it was.
    @Test func survivesStorage() throws {
        var countdown = TrustedCountdown(duration: hours48, at: ClockReading(uptime: 500, server: nil))
        countdown.checkpoint(at: ClockReading(uptime: 500 + 7_200, server: nil))
        let stored = try JSONDecoder().decode(TrustedCountdown.self, from: JSONEncoder().encode(countdown))
        #expect(stored == countdown)
        #expect(stored.remaining(at: ClockReading(uptime: 500 + 10_800, server: nil)) == hours48 - 10_800)
    }

    // After a reboot the uptime starts again near 0: the time since boot adds to the last checkpoint,
    // never more than the real time.
    @Test func rebootWithoutNetwork() {
        var countdown = TrustedCountdown(duration: hours48, at: ClockReading(uptime: 90_000, server: nil))
        countdown.checkpoint(at: ClockReading(uptime: 90_000 + 36_000, server: nil))
        #expect(countdown.elapsed(at: ClockReading(uptime: 600, server: nil)) == 36_000 + 600)
    }

    // The server's time catches it up after a reboot: 48 hours by Apple's clock are 48 hours.
    @Test func rebootWithServerTime() {
        var countdown = TrustedCountdown(duration: hours48, at: ClockReading(uptime: 90_000, server: serverStart))
        countdown.checkpoint(at: ClockReading(uptime: 90_000 + 3_600, server: serverStart.addingTimeInterval(3_600)))
        let afterReboot = ClockReading(uptime: 600, server: serverStart.addingTimeInterval(hours48))
        #expect(countdown.remaining(at: afterReboot) == 0)
    }

    // Started offline: the first server time read later fixes the start, so a later reboot still
    // gets the server's count.
    @Test func serverTimeLearnedLater() {
        var countdown = TrustedCountdown(duration: hours48, at: ClockReading(uptime: 500, server: nil))
        countdown.checkpoint(at: ClockReading(uptime: 500 + 3_600, server: serverStart.addingTimeInterval(3_600)))
        #expect(countdown.startServer == serverStart)
        #expect(countdown.remaining(at: ClockReading(uptime: 10, server: serverStart.addingTimeInterval(hours48))) == 0)
    }
}

// Phase 5b, owner 2026-11-09: the day protection turns on is day 1, with injected dates.
struct StreakTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Sofia")!
        return calendar
    }()

    private func date(_ day: Int, _ month: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func startDayCountsAsDayOne() {
        let start = date(3, 11, 15)
        #expect(Streak.days(since: nil, now: date(10, 11, 12), calendar: calendar) == 0)
        #expect(Streak.days(since: start, now: start, calendar: calendar) == 1)
        #expect(Streak.days(since: start, now: date(3, 11, 23, 59), calendar: calendar) == 1)
        // Yesterday's start: 2.
        #expect(Streak.days(since: start, now: date(4, 11, 0, 1), calendar: calendar) == 2)
        #expect(Streak.days(since: start, now: date(4, 11, 23), calendar: calendar) == 2)
        // Once per day.
        #expect(Streak.days(since: start, now: date(8, 11, 9), calendar: calendar) == 6)
    }

    @Test func startAtMidnight() {
        #expect(Streak.days(since: date(4, 11, 0), now: date(4, 11, 0), calendar: calendar) == 1)
        #expect(Streak.days(since: date(4, 11, 0), now: date(5, 11, 0), calendar: calendar) == 2)
    }

    // 29 March 2026 has 23 hours in Sofia, 25 October 25.
    @Test func daylightSavingDays() {
        #expect(Streak.days(since: date(28, 3, 12), now: date(30, 3, 1), calendar: calendar) == 3)
        #expect(Streak.days(since: date(29, 3, 2), now: date(29, 3, 23), calendar: calendar) == 1)
        #expect(Streak.days(since: date(25, 10, 0, 30), now: date(26, 10, 0, 10), calendar: calendar) == 2)
    }

    // The clock set back: earlier the same day still counts that day, a day before the start counts none.
    @Test func clockBeforeStart() {
        #expect(Streak.days(since: date(4, 11, 12), now: date(4, 11, 9), calendar: calendar) == 1)
        #expect(Streak.days(since: date(4, 11, 12), now: date(3, 11, 12), calendar: calendar) == 0)
    }
}
