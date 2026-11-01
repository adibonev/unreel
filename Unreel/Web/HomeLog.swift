// Debug tool (until Phase 7): lines for Home's URL log from outside the web tabs (redirect,
// protection), kept until BrowserStore has created Home and set `sink` (the automation can launch
// Unreel).
@MainActor
enum HomeLog {
    static var sink: ((String) -> Void)? {
        didSet {
            pending.forEach { sink?($0) }
            pending = []
        }
    }
    private static var pending: [String] = []

    static func write(_ line: String) {
        if let sink {
            sink(line)
        } else {
            pending.append(line)
        }
    }
}
