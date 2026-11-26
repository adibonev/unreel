import SwiftUI
import Testing
import UIKit
@testable import Unreel

// App Review's demo mode (build 132): it opens over onboarding's login step, its Home has the stories and
// friends' posts with no Reel (and no suggested post), Exit goes back to the login step, and the demo PIN
// never touches the real PIN toggles.
@MainActor
struct DemoModeTests {
    @Test func feedHasNoReels() {
        #expect(!DemoFeed.stories.isEmpty)
        #expect(!DemoFeed.shown.isEmpty)
        #expect(DemoFeed.shown.filter { $0.kind == .reel }.isEmpty)
        #expect(DemoFeed.shown.filter { $0.kind == .suggested }.isEmpty)
        // What was left out is what the hero's "Hidden today" counts.
        #expect(DemoFeed.hiddenCount(.reel) == 2)
        #expect(DemoFeed.hiddenCount(.suggested) == 1)
        #expect(DemoFeed.shown.count + DemoFeed.hiddenCount(.reel) + DemoFeed.hiddenCount(.suggested) == DemoFeed.instagram.count)
    }

    @Test func opensAndExitsToLogin() {
        let onboarding = Onboarding.shared
        let step = onboarding.step
        onboarding.setStepForSnapshots(.login)
        defer { onboarding.setStepForSnapshots(step) }
        let demo = DemoMode.shared

        demo.open()
        #expect(demo.isOn)
        // The demo draws with its feed on Home (no web view involved).
        let host = UIHostingController(rootView: DemoModeView())
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        host.view.layoutIfNeeded()

        demo.exit()
        #expect(!demo.isOn)
        #expect(onboarding.step == .login)
    }

    @Test func demoPINOnly() {
        let demo = DemoMode.shared
        let realToggles = PINToggles.shared.on
        demo.open()
        defer { demo.exit() }
        #expect(demo.toggles == PINToggle.onByDefault)

        // Off is free; on needs 1234.
        demo.turnOff(.stories)
        #expect(!demo.toggles.contains(.stories))
        #expect(!demo.allow(.turnOn(.reelsInDMs), pin: "0000"))
        #expect(!demo.toggles.contains(.reelsInDMs))
        #expect(demo.allow(.turnOn(.reelsInDMs), pin: DemoMode.pin))
        #expect(demo.toggles.contains(.reelsInDMs))

        // Stopping with the PIN ends the streak; turning back on is day 1.
        #expect(!demo.allow(.stopProtection, pin: "1111"))
        #expect(!demo.isStopped)
        #expect(demo.allow(.stopProtection, pin: DemoMode.pin))
        #expect(demo.isStopped)
        #expect(demo.streakDays == 0)
        demo.turnBackOn()
        #expect(!demo.isStopped)
        #expect(demo.streakDays == 1)

        // The real toggles never moved, and a new visit starts over.
        #expect(PINToggles.shared.on == realToggles)
        demo.open()
        #expect(demo.toggles == PINToggle.onByDefault)
        #expect(demo.streakDays == DemoMode.startingStreak)
    }

    // Round 3: without the PIN a change waits 48 hours, can be cancelled, and the PIN makes it at once.
    @Test func waitingChanges() {
        let demo = DemoMode.shared
        let realPending = PendingChanges.shared.all.count
        demo.open()
        defer { demo.exit() }
        #expect(demo.waiting.isEmpty)

        demo.startWaiting(.turnOn(.reelsInDMs))
        demo.startWaiting(.turnOn(.reelsInDMs))
        demo.startWaiting(.stopProtection)
        #expect(demo.waiting.map(\.change) == [.turnOn(.reelsInDMs), .stopProtection])
        #expect(!demo.toggles.contains(.reelsInDMs))
        let item = demo.waiting[0]
        #expect(demo.remaining(item, at: item.start) == PendingChanges.delay)
        #expect(abs(demo.remaining(item, at: item.start.addingTimeInterval(3600)) - (PendingChanges.delay - 3600)) < 0.01)
        #expect(demo.remaining(item, at: item.start.addingTimeInterval(PendingChanges.delay + 1)) == 0)

        demo.cancelWaiting(.stopProtection)
        #expect(demo.waiting.map(\.change) == [.turnOn(.reelsInDMs)])
        let allowed = demo.allow(.turnOn(.reelsInDMs), pin: DemoMode.pin)
        #expect(allowed)
        #expect(demo.waiting.isEmpty)

        // The real waiting changes never moved, and a new visit starts with none.
        #expect(PendingChanges.shared.all.count == realPending)
        demo.startWaiting(.turnOn(.stories))
        demo.open()
        #expect(demo.waiting.isEmpty)
    }
}
