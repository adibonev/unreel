import Foundation

// Debug tool (until Phase 7): lines for Home's URL log from outside the web tabs (redirect,
// protection, the extensions), kept until BrowserStore has created Home and set `sink` (the automation
// can launch Unreel). Each line keeps the time it was written.
@MainActor
enum HomeLog {
    static var sink: ((String, Date) -> Void)? {
        didSet {
            pending.forEach { sink?($0.line, $0.time) }
            pending = []
        }
    }
    private static var pending: [(line: String, time: Date)] = []

    static func write(_ line: String, at time: Date = Date.now) {
        if let sink {
            sink(line, time)
        } else {
            pending.append((line: line, time: time))
        }
    }
}
