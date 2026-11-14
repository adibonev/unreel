import Foundation
import Observation

// Phase 6b: onboarding for a fresh install, in order: welcome, Instagram login (the feed without Reels),
// Screen Time, what happens when you open Instagram (2026-11-07), the automation, proof that it works,
// an optional PIN, the paywall (6c). Done is kept in
// the App Group, which goes with the app: a reinstall starts over.
@MainActor
@Observable
final class Onboarding {
    enum Step: Int, CaseIterable {
        case welcome
        case login
        case screenTime
        case whenYouOpen
        case automation
        case proof
        case pin
        case paywall
    }

    static let shared = Onboarding()

    private static let doneKey = "onboardingDone"

    private(set) var isDone: Bool
    private(set) var step = Step.welcome

    private init() {
        if let done = Penalty.defaults?.object(forKey: Self.doneKey) as? Bool {
            isDone = done
        } else {
            // Installs from before 6b were set up by hand.
            isDone = Protection.shared.wasApproved
            Penalty.defaults?.set(isDone, forKey: Self.doneKey)
        }
    }

    func next() {
        guard let next = Step(rawValue: step.rawValue + 1) else {
            isDone = true
            Penalty.defaults?.set(true, forKey: Self.doneKey)
            HomeLog.write("onboarding: done")
            return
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
        step = .welcome
        isDone = false
        Penalty.defaults?.set(false, forKey: Self.doneKey)
        HomeLog.write("onboarding: reset")
    }
}
