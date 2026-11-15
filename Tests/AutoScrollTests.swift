import Foundation
import Testing
@testable import Unreel

// The demo phone's scrolling (owner, 2026-11-15): it starts where the last plan left off, eases to a shorter
// feed's bottom, reaches the bottom about 8 s after the top, and goes back to the top, with no jumps.
struct AutoScrollTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func at(_ seconds: Double) -> Date {
        start.addingTimeInterval(seconds)
    }

    @Test func easeInOut() {
        #expect(AutoScroll.ease(0) < 0.0001)
        #expect(abs(AutoScroll.ease(1) - 1) < 0.0001)
        #expect(abs(AutoScroll.ease(0.5) - 0.5) < 0.0001)
        #expect(AutoScroll.ease(0.25) < 0.25)
        #expect(AutoScroll.ease(0.75) > 0.75)
    }

    @Test func cycleFromTheTop() {
        let scroll = AutoScroll(at: start, from: 0, range: 1000, hold: 0.6)
        #expect(scroll.offset(at: at(0)) == 0)
        #expect(scroll.offset(at: at(0.5)) == 0)
        let halfway = scroll.offset(at: at(0.6 + AutoScroll.down / 2))
        #expect(abs(halfway - 500) < 1)
        let bottom = 0.6 + AutoScroll.down
        #expect(abs(scroll.offset(at: at(bottom)) - 1000) < 0.01)
        #expect(scroll.offset(at: at(bottom + AutoScroll.pauseAtBottom / 2)) == 1000)
        let top = bottom + AutoScroll.pauseAtBottom + AutoScroll.up
        #expect(abs(scroll.offset(at: at(top))) < 0.01)
        #expect(scroll.offset(at: at(top + AutoScroll.pauseAtTop / 2)) == 0)
    }

    // A switch to a shorter feed with the old one scrolled past the new bottom: it starts where it was and
    // eases to the new bottom.
    @Test func settlesOnAShorterFeed() {
        let scroll = AutoScroll(at: start, from: 800, range: 300, hold: 0.6)
        #expect(abs(scroll.offset(at: at(0)) - 800) < 0.01)
        #expect(abs(scroll.offset(at: at(AutoScroll.settle)) - 300) < 0.01)
        #expect(scroll.offset(at: at(AutoScroll.settle + 0.3)) == 300)
        #expect(scroll.offset(at: at(AutoScroll.settle + 0.6 + AutoScroll.pauseAtBottom / 2)) == 300)
    }

    // A switch with the feed above the new bottom: it holds, then scrolls on from there.
    @Test func continuesFromWhereItWas() {
        let scroll = AutoScroll(at: start, from: 200, range: 400, hold: 0.6)
        #expect(scroll.offset(at: at(0)) == 200)
        #expect(abs(scroll.offset(at: at(0.6)) - 200) < 0.01)
        let rest = AutoScroll.down * 200 / 400
        #expect(abs(scroll.offset(at: at(0.6 + rest)) - 400) < 0.01)
        // Every step of a frame moves a little, never a jump.
        var last = scroll.offset(at: at(0))
        for frame in 1...1200 {
            let now = scroll.offset(at: at(Double(frame) / 60))
            #expect(abs(now - last) < 10)
            last = now
        }
    }

    @Test func nothingToScroll() {
        let scroll = AutoScroll(at: start, from: 0, range: 0, hold: 0)
        #expect(scroll.offset(at: at(5)) == 0)
    }
}
