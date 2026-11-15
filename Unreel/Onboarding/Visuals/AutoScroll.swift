import Foundation

// The demo phone's feed scrolling by itself (owner, 2026-11-15): from where it is down to the feed's bottom,
// a pause, back up to the top, a pause, then about 8 s top to bottom again, every move eased in and out. A
// pure function of time, so the position is known at any moment: when the demo switches, a new plan starts
// exactly where the old one is, first easing up to the shorter feed's bottom if the feed got shorter under
// it, then holding while the posts collapse.
struct AutoScroll: Equatable {
    static let down: Double = 8
    static let up: Double = 1.5
    static let pauseAtBottom: Double = 0.8
    static let pauseAtTop: Double = 0.6
    // The move to a shorter feed's bottom, as long as the posts' collapse.
    static let settle: Double = 0.35

    let start: Date
    let from: CGFloat
    let to: CGFloat
    let hold: Double
    // How far the feed scrolls: its height minus the screen's.
    let range: CGFloat

    init(at start: Date, from: CGFloat, range: CGFloat, hold: Double) {
        self.start = start
        self.from = from
        self.to = min(from, range)
        self.hold = hold
        self.range = range
    }

    func offset(at date: Date) -> CGFloat {
        guard range > 0 else { return 0 }
        var time = date.timeIntervalSince(start)
        let settle = from > to ? Self.settle : 0
        if time < settle {
            return from + (to - from) * Self.ease(time / settle)
        }
        time -= settle
        if time < hold {
            return to
        }
        time -= hold
        let firstDown = Self.down * Double((range - to) / range)
        if time < firstDown {
            return to + (range - to) * Self.ease(time / firstDown)
        }
        time -= firstDown
        time = time.truncatingRemainder(dividingBy: Self.pauseAtBottom + Self.up + Self.pauseAtTop + Self.down)
        if time < Self.pauseAtBottom {
            return range
        }
        time -= Self.pauseAtBottom
        if time < Self.up {
            return range * (1 - Self.ease(time / Self.up))
        }
        time -= Self.up
        if time < Self.pauseAtTop {
            return 0
        }
        time -= Self.pauseAtTop
        return range * Self.ease(time / Self.down)
    }

    // SwiftUI's easeInOut, the cubic Bézier through (0.42, 0) and (0.58, 1): x is found by bisection.
    static func ease(_ x: Double) -> CGFloat {
        let x = min(max(x, 0), 1)
        var low = 0.0
        var high = 1.0
        for _ in 0..<24 {
            let middle = (low + high) / 2
            if bezier(middle, 0.42, 0.58) < x {
                low = middle
            } else {
                high = middle
            }
        }
        return CGFloat(bezier((low + high) / 2, 0, 1))
    }

    private static func bezier(_ t: Double, _ first: Double, _ second: Double) -> Double {
        let rest = 1 - t
        return 3 * rest * rest * t * first + 3 * rest * t * t * second + t * t * t
    }
}
