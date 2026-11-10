import Foundation
import Testing
@testable import Unreel

// "Hidden today" (owner, 2026-11-09): each post id once per local day, a new day from 0.
struct HiddenDayTests {
    @Test func countsEachPostOnce() {
        var day = HiddenDay(day: "2026-11-09")
        // #expect can't take a mutating call, so each result goes in a local first.
        let firstReel = day.record(.reel, id: "a", today: "2026-11-09")
        #expect(firstReel)
        let firstSuggested = day.record(.suggested, id: "b", today: "2026-11-09")
        #expect(firstSuggested)
        let secondReel = day.record(.reel, id: "c", today: "2026-11-09")
        #expect(secondReel)
        // A reload or a re-render sends them again.
        let reelAgain = day.record(.reel, id: "a", today: "2026-11-09")
        #expect(!reelAgain)
        let suggestedAgain = day.record(.suggested, id: "b", today: "2026-11-09")
        #expect(!suggestedAgain)
        #expect(day.reels == 2)
        #expect(day.suggested == 1)
    }

    @Test func newDayStartsAtZero() {
        var day = HiddenDay(day: "2026-11-09")
        _ = day.record(.reel, id: "a", today: "2026-11-09")
        _ = day.record(.suggested, id: "b", today: "2026-11-09")
        // The same post on the next day counts again, on its own.
        let nextDay = day.record(.reel, id: "a", today: "2026-11-10")
        #expect(nextDay)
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
