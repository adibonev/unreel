import AppIntents
import Observation
import UIKit

// Phase 3: Instagram → Unreel. A Shortcuts automation (App: Instagram, Is Opened, Run Immediately)
// runs this action, which opens Unreel; Instagram stays installed, so its notifications still come.
// iOS 26+ (post windows, owner 2026-11-09): the action runs in the background and brings Unreel
// forward only when no post window is open, or Instagram → Unreel → Instagram would loop.
struct OpenUnreelIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Unreel"
    // iOS 17–25: Unreel always comes forward. Deprecated from iOS 26, where supportedModes decides.
    static let openAppWhenRun = true

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes {
        [.background, .foreground(.dynamic)]
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        Redirect.shared.didOpenByAutomation()
        Protection.shared.automationDidRun()
        if #available(iOS 26.0, *) {
            await comeForwardUnlessPostWindow()
        }
        return .result()
    }

    // The lines that may be written while Unreel stays in the background go to the App Group's log
    // (Penalty.log), read into the URL log on the next foreground: iOS can end a background launch
    // before then.
    @available(iOS 26.0, *)
    @MainActor
    private func comeForwardUnlessPostWindow() async {
        let isForeground = systemContext.currentMode == .foreground
        if PostMode.shared.remaining != nil {
            Protection.shared.actionStayedInBackground()
            Penalty.log("redirect: window open, stayed in Instagram (ran in the \(isForeground ? "foreground" : "background"))")
            return
        }
        if isForeground {
            HomeLog.write("redirect: ran in the foreground")
            return
        }
        guard systemContext.currentMode.canContinueInForeground else {
            Protection.shared.actionStayedInBackground()
            Penalty.log("redirect: can't bring Unreel forward")
            return
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
            HomeLog.write("redirect: brought Unreel forward")
        } catch {
            Protection.shared.actionStayedInBackground()
            Penalty.log("redirect: bringing Unreel forward failed: \(error)")
        }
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
    private static let proofSkippedKey = "proofSkipped"
    private static let actionWindowMilliseconds = 15000

    private(set) var outcome: Outcome?
    // From "Test now" until the outcome.
    private(set) var isTesting = false
    // The automation's last run this launch (onboarding's proof: the user opened Instagram and landed
    // here).
    private(set) var automationRanAt: Date?
    // Onboarding's proof doesn't open Instagram itself: iOS never ran the automation for a launch made
    // by Unreel (builds 80–81, 5 tries), while Instagram opened from the Home Screen ran it within a
    // second. It watches instead; coming back without the automation shows the help.
    private(set) var cameBackWithoutAutomation = false
    // ~30 s into the proof without the automation: the help shows too (build 86: on iOS 27.2 no
    // "App Is Opened" automation fired at all, so the user may never come back by it).
    private(set) var hasWaitedLong = false
    // The action must run after this to pass the proof.
    private(set) var watchStartedAt: Date?
    // Onboarding's proof was skipped ("Continue without it"); cleared when a later proof passes.
    private(set) var isProofSkipped = Redirect.defaults?.bool(forKey: Redirect.proofSkippedKey) ?? false
    @ObservationIgnored private var isWatching = false
    @ObservationIgnored private var watchLeftAt: Date?
    @ObservationIgnored private var waitTask: Task<Void, Never>?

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

    var hasPassedProof: Bool {
        guard let ranAt = automationRanAt, let watchStartedAt else { return false }
        return ranAt >= watchStartedAt
    }

    var needsProofHelp: Bool {
        cameBackWithoutAutomation || hasWaitedLong
    }

    // The Unreel tab's "Not working": the proof was skipped, or the real Instagram was used (the
    // monitor's last event) after the action last ran, and that was over 24 hours ago.
    var looksBroken: Bool {
        if isProofSkipped {
            return true
        }
        guard let event = Penalty.lastEvent else { return false }
        let lastRun = automationRanAt ?? redirectedAt ?? .distantPast
        return event.time > lastRun && Date().timeIntervalSince(lastRun) > 24 * 3600
    }

    // The intent can't tell the automation's trigger from a run by hand (▶ in Shortcuts), so the log
    // says only that the action ran.
    func didOpenByAutomation() {
        let now = Date()
        Self.defaults?.set(now, forKey: Self.redirectedAtKey)
        automationRanAt = now
        cameBackWithoutAutomation = false
        if isWatching, isProofSkipped {
            setProofSkipped(false)
            write("proof: passed, no longer skipped")
        }
        write("redirect: Open Unreel action ran" + (testStartedAt.map { " (test running, \(Self.milliseconds(since: $0)) ms after its start, app \(Self.stateName))" } ?? ""))
        // The action can run just after Unreel is active again (see appDidBecomeActive).
        if testLeftApp, UIApplication.shared.applicationState == .active {
            finishTest()
        }
    }

    func startWatching() {
        isWatching = true
        watchLeftAt = nil
        watchStartedAt = Date()
        cameBackWithoutAutomation = false
        hasWaitedLong = false
        write("proof: waiting for Instagram (opened from the Home Screen)")
        waitTask?.cancel()
        waitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, !Task.isCancelled, self.isWatching, !self.hasPassedProof else { return }
            self.hasWaitedLong = true
            self.write("proof: still waiting after 30 s")
        }
    }

    func setProofSkipped(_ skipped: Bool) {
        isProofSkipped = skipped
        Self.defaults?.set(skipped, forKey: Self.proofSkippedKey)
    }

    func stopWatching() {
        isWatching = false
        watchLeftAt = nil
        waitTask?.cancel()
        waitTask = nil
    }

    // Instagram's URL scheme is listed in LSApplicationQueriesSchemes, so this needs no launch. Checked at
    // launch and on every foreground (it may be installed or deleted meanwhile), and observable, so the
    // screens that depend on it follow.
    var isInstagramInstalled: Bool {
        #if DEBUG
        if let installed = Self.isInstagramInstalledForSnapshots {
            return installed
        }
        #endif
        return isInstalledAtLastCheck
    }

    #if DEBUG
    // Screenshot tests only (the simulator has no Instagram app).
    static var isInstagramInstalledForSnapshots: Bool?
    #endif

    private var isInstalledAtLastCheck = Redirect.checkInstalled()

    private static func checkInstalled() -> Bool {
        UIApplication.shared.canOpenURL(URL(string: "instagram://")!)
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
        if isWatching {
            watchLeftAt = Date()
            write("proof: left Unreel")
        }
        if isTesting {
            testLeftApp = true
            write("redirect test: left Unreel")
        }
    }

    // Back from Instagram, by the automation or by hand. The action may not have run yet: up to 1 s
    // is left for it before the test ends without it.
    func appDidBecomeActive() {
        let installed = Self.checkInstalled()
        if installed != isInstalledAtLastCheck {
            isInstalledAtLastCheck = installed
            write("Instagram app: " + (installed ? "installed now" : "no longer installed"))
        }
        if isWatching, let leftAt = watchLeftAt {
            watchLeftAt = nil
            write("proof: back in Unreel after \(Self.milliseconds(since: leftAt)) ms")
            // The action can run just after Unreel is active again.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.isWatching, (self.automationRanAt ?? .distantPast) < leftAt else { return }
                    self.cameBackWithoutAutomation = true
                    self.write("proof: back without the automation")
                }
            }
        }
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
