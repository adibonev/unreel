import AppIntents
import Observation
import UIKit

// Phase 3: Instagram → Unreel. A Shortcuts automation (App: Instagram, Is Opened, Run Immediately)
// runs this action, which opens Unreel; Instagram stays installed, so its notifications still come.
struct OpenUnreelIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Unreel"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Redirect.shared.didOpenByAutomation()
        return .result()
    }
}

// When the automation last opened Unreel ("redirected at", in the App Group), and the "Test now"
// check of the Redirect screen: it opens Instagram and, once Unreel is active again, compares that
// time with the test start.
@MainActor
@Observable
final class Redirect {
    enum Outcome: Equatable {
        case works(milliseconds: Int)
        // Back within 3 s, but not by our action: Shortcuts' own "Open App → Unreel" (it reads
        // "Open Unreel" too; build 57).
        case wrongAction
        // Nil: the automation didn't open Unreel (you came back by hand).
        case failed(milliseconds: Int?)
        case instagramMissing
    }

    static let shared = Redirect()

    private static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    private static let redirectedAtKey = "redirectedAt"
    private static let testStartedAtKey = "redirectTestStartedAt"
    private static let maxMilliseconds = 3000

    private(set) var outcome: Outcome?
    // From "Test now" until the outcome.
    private(set) var isTesting = false

    // Lines for Home's URL log, kept until BrowserStore has created Home and set `log` (the
    // automation can launch Unreel).
    @ObservationIgnored var log: ((String) -> Void)? {
        didSet {
            pendingLog.forEach { log?($0) }
            pendingLog = []
        }
    }
    @ObservationIgnored private var pendingLog: [String] = []
    @ObservationIgnored private var testLeftApp = false
    // When Unreel was active again during the test.
    @ObservationIgnored private var testBackAt: Date?

    private var redirectedAt: Date? {
        Self.defaults?.object(forKey: Self.redirectedAtKey) as? Date
    }

    // Stored, so a test still ends if iOS ended Unreel while Instagram was open.
    private var testStartedAt: Date? {
        get { Self.defaults?.object(forKey: Self.testStartedAtKey) as? Date }
        set { Self.defaults?.set(newValue, forKey: Self.testStartedAtKey) }
    }

    func didOpenByAutomation() {
        Self.defaults?.set(Date(), forKey: Self.redirectedAtKey)
        write("redirect: opened by automation")
        // The action can run just after Unreel is active again (see appDidBecomeActive).
        if testLeftApp, UIApplication.shared.applicationState == .active {
            finishTest()
        }
    }

    func startTest() {
        guard !isTesting else { return }
        outcome = nil
        isTesting = true
        testLeftApp = false
        testStartedAt = Date()
        Task {
            let opened = await UIApplication.shared.open(URL(string: "instagram://")!)
            guard !opened else { return }
            testStartedAt = nil
            isTesting = false
            outcome = .instagramMissing
            write("redirect test: Instagram isn't installed")
        }
    }

    // Not the background: the automation can bring Unreel back before it gets there.
    func appWillResignActive() {
        if isTesting {
            testLeftApp = true
        }
    }

    // Back from Instagram, by the automation or by hand. The action may not have run yet: up to 1 s
    // is left for it before the test ends without it.
    func appDidBecomeActive() {
        guard let startedAt = testStartedAt, testLeftApp || !isTesting else { return }
        testLeftApp = true
        testBackAt = Date()
        if let redirectedAt, redirectedAt >= startedAt {
            finishTest()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                self?.finishTest()
            }
        }
    }

    private func finishTest() {
        guard let startedAt = testStartedAt else { return }
        let backAt = testBackAt
        testStartedAt = nil
        isTesting = false
        testLeftApp = false
        testBackAt = nil
        guard let redirectedAt, redirectedAt >= startedAt else {
            // Back this fast without our action, the automation ran another one (coming back by hand
            // takes longer).
            if let backAt, backAt.timeIntervalSince(startedAt) * 1000 <= Double(Self.maxMilliseconds) {
                outcome = .wrongAction
                write("redirect test: works but wrong action (Open App)")
            } else {
                outcome = .failed(milliseconds: nil)
                write("redirect test: failed (not opened by the automation)")
            }
            return
        }
        let milliseconds = Int(redirectedAt.timeIntervalSince(startedAt) * 1000)
        if milliseconds <= Self.maxMilliseconds {
            outcome = .works(milliseconds: milliseconds)
            write("redirect test: works in \(milliseconds) ms")
        } else {
            outcome = .failed(milliseconds: milliseconds)
            write("redirect test: failed (opened by the automation after \(milliseconds) ms)")
        }
    }

    private func write(_ line: String) {
        if let log {
            log(line)
        } else {
            pendingLog.append(line)
        }
    }
}
