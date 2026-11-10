import Foundation
import Testing
@testable import Unreel

// "Hidden today" (owner, 2026-11-09): each post id once per local day, a new day from 0.
struct HiddenDayTests {
    @Test func countsEachPostOnce() {
        var day = HiddenDay(day: "2026-11-09")
        let ok1 = day.record(.reel, id: "a", today: "2026-11-09")
        #expect(ok1)
        let ok2 = day.record(.suggested, id: "b", today: "2026-11-09")
        #expect(ok2)
        let ok3 = day.record(.reel, id: "c", today: "2026-11-09")
        #expect(ok3)
        // A reload or a re-render sends them again.
        let ok4 = day.record(.reel, id: "a", today: "2026-11-09")
        #expect(!ok4)
        let ok5 = day.record(.suggested, id: "b", today: "2026-11-09")
        #expect(!ok5)
        #expect(day.reels == 2)
        #expect(day.suggested == 1)
    }

    @Test func newDayStartsAtZero() {
        var day = HiddenDay(day: "2026-11-09")
        _ = day.record(.reel, id: "a", today: "2026-11-09")
        _ = day.record(.suggested, id: "b", today: "2026-11-09")
        // The same post on the next day counts again, on its own.
        let ok6 = day.record(.reel, id: "a", today: "2026-11-10")
        #expect(ok6)
        #expect(day == HiddenDay(day: "2026-11-10", reels: 1, suggested: 0, ids: ["a"]))
    }

    @Test func survivesStorage() throws {
        var day = HiddenDay(day: "2026-11-09")
        _ = day.record(.suggested, id: "b", today: "2026-11-09")
        let stored = try JSONDecoder().decode(HiddenDay.self, from: JSONEncoder().encode(day))
        #expect(stored == day)
        #expect(!stored.ids.isEmpty)
    }

    // The local date: just before and after midnight in Sofia.
    @Test func keyIsTheLocalDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Sofia")!
        let beforeMidnight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 23, minute: 59))!
        #expect(HiddenDay.key(for: beforeMidnight, calendar: calendar) == "2026-11-09")
        #expect(HiddenDay.key(for: beforeMidnight.addingTimeInterval(120), calendar: calendar) == "2026-11-10")
    }
}
