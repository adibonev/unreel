import StoreKit
import Testing
@testable import Unreel

// 6c: the paywall's trial wording waits for StoreKit's answer on eligibility (nil = not known yet, or
// StoreKit didn't answer). Not known shows the plain plan, never a guess; then eligible → the trial, or
// trial used → still the plain plan.
struct TrialOfferTests {
    // The monthly and yearly plans' offer: one free week.
    private func trialDays(isEligible: Bool?) -> Int? {
        Purchases.trialDays(isEligible: isEligible, isFreeTrial: true, unit: .week, value: 1)
    }

    @Test func notKnownThenEligible() {
        #expect(trialDays(isEligible: nil) == nil)
        #expect(trialDays(isEligible: true) == 7)
    }

    @Test func notKnownThenTrialUsed() {
        #expect(trialDays(isEligible: nil) == nil)
        #expect(trialDays(isEligible: false) == nil)
    }

    // An introductory offer that isn't free is never called a free trial.
    @Test func onlyAFreeTrial() {
        #expect(Purchases.trialDays(isEligible: true, isFreeTrial: false, unit: .week, value: 1) == nil)
        #expect(Purchases.trialDays(isEligible: true, isFreeTrial: true, unit: .day, value: 3) == 3)
    }
}
