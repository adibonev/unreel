import Foundation

// v1 addition (owner, 2026-11-09): a window in the real Instagram app for what instagram.com can't do
// (posting with music, Close Friends, Repost, Live, calls). No PIN, a deliberate exception to "less
// strict = PIN or 48 h": at most 2 a local day, 15 minutes each. In the App Group, so the Open Unreel
// action (it leaves Unreel in the background meanwhile), the monitor (no shield meanwhile, and the end
// is a new count start) and the app read the same window.
struct PostWindow: Codable, Equatable {
    static let duration: TimeInterval = 15 * 60
    static let perDay = 2
    private static let key = "postWindow"

    // The current or last window by continuous uptime (counts sleep, the same in the app and its
    // extensions): setting the clock back can't stretch it, and a reboot ends it.
    var startUptime: TimeInterval = 0
    var endUptime: TimeInterval = 0
    // Its end by the clock: the monitor's new count start.
    var endsAt = Date.distantPast
    // When the recent windows started, for the 2 a day.
    var starts: [Date] = []

    static var uptime: TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
    }

    static func load() -> PostWindow {
        Penalty.defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(PostWindow.self, from: $0) } ?? PostWindow()
    }

    func save() {
        Penalty.defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    // Nil when no window is open.
    func remaining(atUptime uptime: TimeInterval) -> TimeInterval? {
        uptime >= startUptime && uptime < endUptime ? endUptime - uptime : nil
    }

    func used(on day: Date, calendar: Calendar) -> Int {
        starts.filter { calendar.isDate($0, inSameDayAs: day) }.count
    }

    // `day` counts the windows (the server's date when known, so a clock set forward doesn't give more),
    // `now` is the clock the monitor reads. False while one is open or none is left that day.
    mutating func start(day: Date, now: Date, uptime: TimeInterval, calendar: Calendar) -> Bool {
        guard remaining(atUptime: uptime) == nil, used(on: day, calendar: calendar) < Self.perDay else { return false }
        startUptime = uptime
        endUptime = uptime + Self.duration
        endsAt = now.addingTimeInterval(Self.duration)
        starts = Array((starts + [day]).suffix(Self.perDay * 2))
        return true
    }

    // Ending early is stricter, so it's free; the window still counts.
    mutating func end(now: Date, uptime: TimeInterval) {
        guard remaining(atUptime: uptime) != nil else { return }
        endUptime = uptime
        endsAt = now
    }
}
