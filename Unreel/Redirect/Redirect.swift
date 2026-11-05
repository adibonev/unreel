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
        Protection.shared.automationDidRun()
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
        // Our action ran within 15 s. Over 3 s is still a pass: it includes Instagram's own start,
        // 2.9 s cold on the owner's phone (build 58), longer on slower ones.
        case works(milliseconds: Int)
        // Back within 3 s, but not by our action: Shortcuts' own "Open App → Unreel" (it reads
        // "Open Unreel" too; build 57).
        case wrongAction
        // The automation didn't open Unreel (you came back by hand), or only after 15 s.
        case failed
        case instagramMissing
    }

    static let shared = Redirect()
    static let slowMilliseconds = 3000

    private static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    private static let redirectedAtKey = "redirectedAt"
    private static let testStartedAtKey = "redirectTestStartedAt"
    private static let actionWindowMilliseconds = 15000

    private(set) var outcome: Outcome?
    // From "Test now" until the outcome.
    private(set) var isTesting = false
    // The automation's last run this launch (onboarding's proof: the user opened Instagram and landed
    // here).
    private(set) var automationRanAt: Date?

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
        let now = Date()
        Self.defaults?.set(now, forKey: Self.redirectedAtKey)
        automationRanAt = now
        write("redirect: opened by automation" + (testStartedAt.map { " (test running, \(Self.milliseconds(since: $0)) ms after its start, app \(Self.stateName))" } ?? ""))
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
        write("redirect test: started (automation last ran " + (redirectedAt.map { "\(Self.milliseconds(since: $0)) ms ago" } ?? "never") + ")")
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
            write("redirect test: left Unreel")
        }
    }

    // Back from Instagram, by the automation or by hand. The action may not have run yet: up to 1 s
    // is left for it before the test ends without it.
    func appDidBecomeActive() {
        guard let startedAt = testStartedAt, testLeftApp || !isTesting else { return }
        testLeftApp = true
        testBackAt = Date()
        if let redirectedAt, redirectedAt >= startedAt {
            write("redirect test: back after \(Self.milliseconds(since: startedAt)) ms, the automation ran")
            finishTest()
            return
        }
        write("redirect test: back after \(Self.milliseconds(since: startedAt)) ms, the automation hasn't run yet: waiting 1 s")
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
        let milliseconds = redirectedAt.map { Int($0.timeIntervalSince(startedAt) * 1000) }
        if let milliseconds, milliseconds >= 0, milliseconds <= Self.actionWindowMilliseconds {
            outcome = .works(milliseconds: milliseconds)
            write("redirect test: works in \(milliseconds) ms")
        } else if let backAt, backAt.timeIntervalSince(startedAt) * 1000 <= Double(Self.slowMilliseconds) {
            // Back this fast without our action, the automation ran another one (coming back by hand
            // takes longer).
            outcome = .wrongAction
            write("redirect test: works but wrong action (Open App)")
        } else {
            outcome = .failed
            if let milliseconds, milliseconds >= 0 {
                write("redirect test: failed (opened by the automation after \(milliseconds) ms)")
            } else {
                write("redirect test: failed (not opened by the automation)")
            }
        }
    }

    private static func milliseconds(since date: Date) -> Int {
        Int(Date().timeIntervalSince(date) * 1000)
    }

    private static var stateName: String {
        switch UIApplication.shared.applicationState {
        case .active: "active"
        case .inactive: "inactive"
        case .background: "background"
        @unknown default: "unknown"
        }
    }

    private func write(_ line: String) {
        HomeLog.write(line)
    }
}
