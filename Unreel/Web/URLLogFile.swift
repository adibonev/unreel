import Foundation

// Debug tool (until Phase 7): every URL log line also goes to a file in Caches, so the run before
// a restart can still be shared (build 65: Unreel restarted and the run we needed was gone). The
// first line of a run moves the last run's file to "previous". Capped: past 2 MB the oldest half
// goes. Written only with the debug tools compiled in (D8, owner 2026-11-16): the submission build, which
// App Review and the App Store get, never writes it (the Privacy Policy says nothing of a log). A receipt
// check can't tell: App Review's install has a sandbox receipt, like TestFlight's.
@MainActor
enum URLLogFile {
    static let isWritten: Bool = {
        #if UNREEL_DEBUG_TOOLS
        return true
        #else
        return false
        #endif
    }()

    private static let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    private static let currentURL = directory.appendingPathComponent("url-log-current.txt")
    private static let previousURL = directory.appendingPathComponent("url-log-previous.txt")
    private static let maxBytes = 2_000_000
    private static var handle: FileHandle? = startRun()
    private static var bytes = 0

    static func append(tab: String, line: String) {
        guard isWritten else { return }
        let data = Data((tab + "\t" + line + "\n").utf8)
        guard let handle, (try? handle.write(contentsOf: data)) != nil else { return }
        bytes += data.count
        if bytes > maxBytes {
            dropOldestHalf()
        }
    }

    // The previous run, grouped by tab, under a line that says whether it ended normally: its last
    // lifecycle line is "app background" (iOS may end a suspended app any time), not "app foreground".
    static func previousRun() -> String? {
        guard let text = try? String(contentsOf: previousURL, encoding: .utf8), !text.isEmpty else { return nil }
        var tabs: [String] = []
        var lines: [String: [String]] = [:]
        var endedInBackground = false
        for entry in text.split(separator: "\n") {
            let parts = entry.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let tab = String(parts[0])
            let line = String(parts[1])
            if lines[tab] == nil {
                tabs.append(tab)
            }
            lines[tab, default: []].append(line)
            if line.hasSuffix(" app background -") {
                endedInBackground = true
            } else if line.hasSuffix(" app foreground -") {
                endedInBackground = false
            }
        }
        let marker = endedInBackground
            ? "ended normally (last went to the background)"
            : "did NOT end normally (last seen in the foreground: crash or killed)"
        return "=== previous run: \(marker) ===\n\n"
            + tabs.map { "== \($0) ==\n" + (lines[$0] ?? []).joined(separator: "\n") }.joined(separator: "\n\n")
    }

    private static func startRun() -> FileHandle? {
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: previousURL)
        try? fileManager.moveItem(at: currentURL, to: previousURL)
        fileManager.createFile(atPath: currentURL.path, contents: nil)
        return try? FileHandle(forWritingTo: currentURL)
    }

    private static func dropOldestHalf() {
        try? handle?.close()
        let data = (try? Data(contentsOf: currentURL)) ?? Data()
        var kept = data.suffix(maxBytes / 2)
        if let newline = kept.firstIndex(of: UInt8(ascii: "\n")) {
            kept = kept[kept.index(after: newline)...]
        }
        try? Data(kept).write(to: currentURL)
        bytes = kept.count
        handle = try? FileHandle(forWritingTo: currentURL)
        _ = try? handle?.seekToEnd()
    }
}
