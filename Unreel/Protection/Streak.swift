import Foundation

// Phase 5b: the streak "days protected". Owner, 2026-11-09: the day protection turns on is day 1, and
// each calendar day after it adds one: the calendar days from the start's day to today, both included
// (device dates; DST-safe). Device only; Protection resets the start only when protection definitely
// ended, and a reinstall clears it.
enum Streak {
    static func days(since start: Date?, now: Date, calendar: Calendar) -> Int {
        guard let start else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: now)).day ?? 0
        // 0 when the clock was set back before the start's day.
        return max(0, days + 1)
    }
}
