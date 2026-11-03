import Foundation

// Phase 5b: the 48 hours (and the PIN lock's hour) are measured without the device clock, so changing
// it doesn't shorten them. Two sources, neither ever ahead of the real time: the phone's continuous
// uptime (counts sleep, starts again at 0 after a reboot) and the time in an HTTPS response's Date
// header from Apple's server, once read since this boot.
struct ClockReading {
    let uptime: TimeInterval
    let server: Date?
}

// A duration counted with ClockReadings, kept (Codable) across force-quits and reboots. The elapsed
// time is checkpointed with the uptime it was read at: after a reboot the uptime since boot adds to
// it (less than the real time, never more), and the server's time catches it up once it's known.
struct TrustedCountdown: Codable, Equatable {
    let duration: TimeInterval
    // Read at the start, or worked out from the first server time read later.
    private(set) var startServer: Date?
    private(set) var elapsedAtCheckpoint: TimeInterval = 0
    private(set) var uptimeAtCheckpoint: TimeInterval

    init(duration: TimeInterval, at reading: ClockReading) {
        self.duration = duration
        startServer = reading.server
        uptimeAtCheckpoint = reading.uptime
    }

    func elapsed(at reading: ClockReading) -> TimeInterval {
        // A lower uptime means a reboot since the checkpoint: the uptime since boot is part of the time
        // since then. A higher one after a reboot still counts less than the real time.
        let sinceCheckpoint = reading.uptime >= uptimeAtCheckpoint ? reading.uptime - uptimeAtCheckpoint : reading.uptime
        let byUptime = elapsedAtCheckpoint + sinceCheckpoint
        guard let server = reading.server, let startServer else { return byUptime }
        return max(byUptime, server.timeIntervalSince(startServer))
    }

    func remaining(at reading: ClockReading) -> TimeInterval {
        max(0, duration - elapsed(at: reading))
    }

    // After each look, so a reboot loses at most the time since the last one.
    mutating func checkpoint(at reading: ClockReading) {
        elapsedAtCheckpoint = elapsed(at: reading)
        uptimeAtCheckpoint = reading.uptime
        if startServer == nil, let server = reading.server {
            startServer = server.addingTimeInterval(-elapsedAtCheckpoint)
        }
    }
}

@MainActor
final class TrustedClock {
    static let shared = TrustedClock()

    // Any HTTPS response carries the server's Date; HEAD keeps it small.
    private static let url = URL(string: "https://www.apple.com/")!
    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    private let session = URLSession(configuration: .ephemeral)
    // The server's time and the uptime it was read at; in memory, so valid for this boot only.
    private var serverAnchor: (server: Date, uptime: TimeInterval)?
    private var isSyncing = false

    // Continuous uptime: CLOCK_MONOTONIC keeps counting while the phone sleeps.
    static var uptime: TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
    }

    var reading: ClockReading {
        let uptime = Self.uptime
        return ClockReading(uptime: uptime, server: serverAnchor.map { $0.server.addingTimeInterval(uptime - $0.uptime) })
    }

    // On every open until it has the server's time (then the uptime carries it). True if it got it.
    func syncIfNeeded() async -> Bool {
        guard serverAnchor == nil, !isSyncing else { return false }
        isSyncing = true
        defer { isSyncing = false }
        var request = URLRequest(url: Self.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await session.data(for: request)
            let uptime = Self.uptime
            guard let header = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Date"),
                  let server = Self.dateFormat.date(from: header) else {
                HomeLog.write("trusted time: no Date header")
                return false
            }
            serverAnchor = (server, uptime)
            HomeLog.write("trusted time: \(header), device clock \(Int(Date.now.timeIntervalSince(server).rounded())) s off")
            return true
        } catch {
            HomeLog.write("trusted time: unavailable (\(error.localizedDescription))")
            return false
        }
    }
}
