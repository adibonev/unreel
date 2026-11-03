import Foundation

// Phase 5b: the streak "days protected". A day counts once it's over and protection was on all of it:
// the full calendar days between the start of protection and now (device dates; DST-safe). Device
// only; Protection resets the start when protection stops or is off, and a reinstall clears it.
enum Streak {
    static func days(since start: Date?, now: Date, calendar: Calendar) -> Int {
        guard let start, now > start else { return 0 }
        let startDay = calendar.startOfDay(for: start)
        // A start at midnight sharp counts that day.
        guard let firstFullDay = startDay == start ? startDay : calendar.date(byAdding: .day, value: 1, to: startDay) else { return 0 }
        let today = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: firstFullDay, to: today).day ?? 0)
    }
}
