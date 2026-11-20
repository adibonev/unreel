import Foundation
import Observation

// Phase 6b: onboarding for a fresh install, in order: welcome (the story), the time question and its
// number (D4.2; the number only with an answer), the before/after demo and how it works (D4 flow, owner
// 2026-11-14), Instagram login (the feed without Reels), Screen Time, what happens when you open
// Instagram (2026-11-07), the automation, proof that it works, an optional PIN, ad measurement (1.0.1,
// only where the user must agree first: MetaConsent), the paywall (6c). Done is kept in the App Group,
// which goes with the app: a reinstall starts over.
@MainActor
@Observable
final class Onboarding {
    enum Step: Int, CaseIterable {
        case welcome
        case time
        case number
        case demo
        case howItWorks
        case login
        case screenTime
        case whenYouOpen
        case automation
        case proof
        case pin
        case adMeasurement
        case paywall
    }

    static let shared = Onboarding()

    private static let doneKey = "onboardingDone"
    private static let dailyTimeKey = "onboardingDailyTime"

    private(set) var isDone: Bool
    private(set) var step = Step.welcome
    // The question's answer (D4.2): kept on this iPhone only, in the app's own defaults (not the App Group),
    // and never sent anywhere ("Data Not Collected"). The end screen shows it (D4.4); nothing else reads it.
    // A reinstall deletes it, so a new onboarding asks again.
    private(set) var dailyTime = UserDefaults.standard.string(forKey: Onboarding.dailyTimeKey).flatMap(DailyTime.init(rawValue:))

    private init() {
        if let done = Penalty.defaults?.object(forKey: Self.doneKey) as? Bool {
            isDone = done
        } else {
            // Installs from before 6b were set up by hand.
            isDone = Protection.shared.wasApproved
            Penalty.defaults?.set(isDone, forKey: Self.doneKey)
        }
    }

    func answer(_ time: DailyTime?) {
        dailyTime = time
        UserDefaults.standard.set(time?.rawValue, forKey: Self.dailyTimeKey)
    }

    // The question, its number and the demo have a way back: the demo to the number (or to the question
    // after "Not sure", which has no number), the number to the question, the question to the welcome.
    var canGoBack: Bool {
        step == .time || step == .number || step == .demo
    }

    func back() {
        guard canGoBack else { return }
        switch step {
        case .demo: step = dailyTime?.daysPerYear == nil ? .time : .number
        case .number: step = .time
        default: step = .welcome
        }
        HomeLog.write("onboarding: back to \(step)")
    }

    func next() {
        guard var next = Step(rawValue: step.rawValue + 1) else {
            isDone = true
            Penalty.defaults?.set(true, forKey: Self.doneKey)
            HomeLog.write("onboarding: done")
            // D4.4: the first run's tips over the real UI.
            CoachMarks.shared.start()
            return
        }
        // "Not sure" has no number.
        if next == .number, dailyTime?.daysPerYear == nil {
            next = .demo
        }
        // Without the Instagram app there's nothing to redirect (owner, 2026-11-15): Screen Time access
        // alone sets protection up (the web filter), and the automation's steps are skipped.
        if step == .screenTime, !Redirect.shared.isInstagramInstalled {
            if Protection.shared.selection.applicationTokens.isEmpty {
                Protection.shared.setUpWithoutApp()
            }
            HomeLog.write("onboarding: no Instagram app, skipping the automation")
            next = .pin
        }
        // 1.0.1 (owner, 2026-11-20): only where Meta app events need the user's OK and there's no answer yet.
        if next == .adMeasurement, !MetaConsent.shared.shouldAsk {
            next = .paywall
        }
        if step == .proof {
            Redirect.shared.stopWatching()
        }
        step = next
        if next == .proof {
            Redirect.shared.startWatching()
        }
        HomeLog.write("onboarding: \(next)")
    }

    // "Continue without it": the automation never brought the user back. Kept, so the Unreel tab shows
    // it as not working with "Test again".
    func skipProof() {
        let redirect = Redirect.shared
        HomeLog.write("onboarding: proof skipped (" + (redirect.cameBackWithoutAutomation ? "came back without the automation" : "waited 30 s") + ")")
        redirect.setProofSkipped(true)
        next()
    }

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift). Debug builds only: TestFlight archives
    // Release, so testers never get it. Shows the given step as it is, without next()'s side effects (the
    // proof's watching, the log) and without saving anything; the tests put the step back afterwards.
    func setStepForSnapshots(_ step: Step) {
        self.step = step
    }
    #endif

    // Debug tool (until Phase 7): run it again on a set-up phone, like a fresh install: the PIN (a
    // reinstall deletes it) and the changes waiting 48 hours go too.
    func reset() {
        Redirect.shared.stopWatching()
        if PINLock.shared.isSet {
            PINLock.shared.remove()
        }
        PendingChanges.shared.cancelAll()
        Redirect.shared.setProofSkipped(false)
        MetaConsent.shared.reset()
        answer(nil)
        step = .welcome
        isDone = false
        Penalty.defaults?.set(false, forKey: Self.doneKey)
        HomeLog.write("onboarding: reset")
    }
}
