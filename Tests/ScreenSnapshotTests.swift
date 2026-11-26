import StoreKitTest
import SwiftUI
import UIKit
import XCTest
@testable import Unreel

// D0 of the design plan: pictures of every screen so Claude can see the UI without a Mac.
// Runs only from .github/workflows/screenshots.yml, which sets TEST_RUNNER_SNAPSHOT_DIR (xcodebuild
// passes it to the test as SNAPSHOT_DIR); everywhere else (filter-tests.yml) every test is skipped.
// Each screen is drawn full screen in its own window on the simulator the workflow picked, so the safe
// areas and the size are that phone's. Light and dark at the default text size; with SNAPSHOT_FULL (the
// workflow's "full" input) the largest text size too. SNAPSHOT_ONLY (its "only" input) draws just the
// screens whose names contain it, or any of its comma-separated parts. The language is the run's (`xcodebuild -testLanguage`, also in
// SNAPSHOT_LANG for the file names). Nothing is compared: the PNGs are the output, named
// <screen>[-<state>][-p<page>]__<lang>-<variant>.png.
//
// States the simulator can't reach (no Screen Time; the 48 hours run on uptime; no Instagram feed) are set
// through DEBUG-only seams, Protection.setSnapshotState, PendingChanges.setForSnapshots,
// HiddenToday.setForSnapshots, Milestones.setForSnapshots, and for onboarding Onboarding.setStepForSnapshots,
// Redirect.isInstagramInstalledForSnapshots (installed in every test unless it says otherwise; the
// simulator has none), Protection.setWithoutAppForSnapshots, PhoneFeedMock.storyFrameForSnapshots (the story's loop held at one moment), PhoneFeedMock.demoScrollForSnapshots
// (the demo's scrolling feed held in one place), FeedDemo.startsFilteredForSnapshots,
// OnboardingView.isLoggedInForSnapshots, HowUnreelWorksView(screen:) and ClipView.isStillForSnapshots (the
// feed clips as one still frame, so every picture shows the same frame); the PIN lock, the ended trial and
// the active plan go through the app's own rules (PINLock, a local StoreKit session). Each test puts back
// what it changed. SNAPSHOT_VARIANTS (e.g. "light") keeps only those variants: the App Store run is light only.
@MainActor
final class ScreenSnapshotTests: XCTestCase {
    private struct Variant {
        let name: String
        let style: UIUserInterfaceStyle
        let typeSize: DynamicTypeSize
    }

    private static let allVariants: [Variant] = [
        Variant(name: "light", style: .light, typeSize: .large),
        Variant(name: "dark", style: .dark, typeSize: .large),
        Variant(name: "light-xxxl", style: .light, typeSize: .accessibility2),
    ]

    // Full length: at most this many pictures per variant (the largest text size is the longest).
    private static let maxPages = 15

    // One local StoreKit session for the whole run (Unreel.storekit, copied into the test bundle).
    private static var storeKitSession: SKTestSession?

    private var outputDirectory: URL!
    private var language = "en"
    private var isFull = false
    private var only = ""
    private var variantNames = ""

    // The cheap default: light and dark; the full run adds the largest text size.
    private var variants: [Variant] {
        // SNAPSHOT_VARIANTS picks from all of them, so a cheap run can also take the largest text size.
        let wanted = variantNames.split(separator: ",").map(String.init)
        guard wanted.isEmpty else { return Self.allVariants.filter { wanted.contains($0.name) } }
        return isFull ? Self.allVariants : Array(Self.allVariants.prefix(2))
    }

    override func setUpWithError() throws {
        guard let path = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Screenshots run only from the screenshots workflow (SNAPSHOT_DIR not set).")
        }
        outputDirectory = URL(fileURLWithPath: path)
        language = ProcessInfo.processInfo.environment["SNAPSHOT_LANG"] ?? "en"
        isFull = ProcessInfo.processInfo.environment["SNAPSHOT_FULL"] == "true"
        only = ProcessInfo.processInfo.environment["SNAPSHOT_ONLY"] ?? ""
        variantNames = ProcessInfo.processInfo.environment["SNAPSHOT_VARIANTS"] ?? ""
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        ClipView.isStillForSnapshots = true
        Redirect.isInstagramInstalledForSnapshots = true
        // Before any paywall loads its plans, so every paywall gets plans, prices and trial eligibility
        // from the same place. Run 42864494825's trial-ended paywall said "Start 7-day free trial", most
        // likely because the plain paywall had loaded the plans from Apple's sandbox before the session
        // existed, and the trial was used only in the session.
        if Self.storeKitSession == nil {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Unreel", withExtension: "storekit"))
            let session = try SKTestSession(contentsOf: url)
            session.disableDialogs = true
            session.clearTransactions()
            Self.storeKitSession = session
        }
    }

    override func tearDownWithError() throws {
        ClipView.isStillForSnapshots = false
        Redirect.isInstagramInstalledForSnapshots = nil
    }

    // The app's own store (the test runs inside the app), so no second BrowserStore with its side effects.
    private var appStore: BrowserStore {
        get throws {
            let delegate = UIApplication.shared.connectedScenes.compactMap { $0.delegate as? SceneDelegate }.first
            return try XCTUnwrap(delegate?.store, "The app's scene isn't connected")
        }
    }

    // Onboarding as it's seen, through DEBUG-only seams: Onboarding.setStepForSnapshots shows a step
    // without next()'s side effects, and the D4 flow's steps are shot in their states. The story at two
    // moments of its loop (the Reel playing, and under its chip, which is also Reduce Motion's still), the
    // demo on Instagram and on With Unreel, how it works, and the login step logged out and logged in. The
    // simulator has no Screen Time and no Instagram, so the Screen Time step asks for access and the proof
    // step says Instagram isn't installed. Everything is put back.
    func testOnboarding() async throws {
        let store = try appStore
        let onboarding = Onboarding.shared
        let before = onboarding.step
        // As the simulator is: no Instagram app, so the proof step says it isn't installed.
        Redirect.isInstagramInstalledForSnapshots = false
        defer {
            onboarding.setStepForSnapshots(before)
            PhoneFeedMock.storyFrameForSnapshots = nil
            PhoneFeedMock.demoScrollForSnapshots = nil
            FeedDemo.startsFilteredForSnapshots = false
            OnboardingView.isLoggedInForSnapshots = nil
        }
        onboarding.setStepForSnapshots(.welcome)
        for (name, frame) in [("onb-story-reel", .reel), ("onb-story", .hidden)] as [(String, PhoneFeedMock.StoryFrame)] {
            PhoneFeedMock.storyFrameForSnapshots = frame
            try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
        }
        onboarding.setStepForSnapshots(.demo)
        for (name, isFiltered) in [("onb-demo", false), ("onb-demo-unreel", true)] {
            // Instagram's feed scrolled to its first Reel; the feed with Unreel from the top.
            FeedDemo.startsFilteredForSnapshots = isFiltered
            PhoneFeedMock.demoScrollForSnapshots = isFiltered ? .top : .firstReel
            try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
        }
        onboarding.setStepForSnapshots(.howItWorks)
        try await snapshot("onb-how-it-works", fullLength: true) { OnboardingView(store: store) }
        onboarding.setStepForSnapshots(.login)
        for (name, isLoggedIn) in [("onb-login", false), ("onb-login-done", true)] {
            OnboardingView.isLoggedInForSnapshots = isLoggedIn
            try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
        }
        // The question's steps have their own test (testOnboardingQuestion).
        let shotAbove: [Onboarding.Step] = [.welcome, .time, .number, .demo, .howItWorks, .login, .paywall]
        for step in Onboarding.Step.allCases where !shotAbove.contains(step) {
            onboarding.setStepForSnapshots(step)
            try await snapshot("onboarding-\(step)", fullLength: true) { OnboardingView(store: store) }
        }
    }

    // Round 3 (App Review, 2026-11-26): "Try demo" on the login step shows without scrolling. The review
    // device is an iPad Pro 11-inch; up to iPadOS 26 an iPhone-only app runs there in an iPhone-size window,
    // and the iPhone SE (2nd and 3rd generation), the smallest iPhone iOS 17 runs on, is 375 x 667 points.
    // "se" has the SE's status bar; "ipad" is the same size with a little less room (a taller status bar
    // and a home indicator), for margin. Drawn at that size whatever the simulator, at the top left; the
    // test fails if the page would scroll. It runs in every language of the run (the workflow's inputs).
    func testLoginStepSizes() async throws {
        let store = try appStore
        let onboarding = Onboarding.shared
        let before = onboarding.step
        defer {
            onboarding.setStepForSnapshots(before)
            OnboardingView.isLoggedInForSnapshots = nil
        }
        onboarding.setStepForSnapshots(.login)
        OnboardingView.isLoggedInForSnapshots = false
        let sizes: [(String, CGSize, EdgeInsets)] = [
            ("se", CGSize(width: 375, height: 667), EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0)),
            ("ipad", CGSize(width: 375, height: 667), EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 0)),
        ]
        let lang = language
        for (name, size, insets) in sizes {
            let check: (UIView) throws -> Void = { view in
                let scrollView = try XCTUnwrap(Self.mainScrollView(in: view), "No scroll view on the login step")
                let inset = scrollView.adjustedContentInset
                XCTAssertLessThanOrEqual(scrollView.contentSize.height + inset.top + inset.bottom, scrollView.bounds.height + 1,
                                         "The login step scrolls at \(name) in \(lang), so Try demo may be out of sight")
            }
            try await snapshot("onb-login-\(name)", check: check) {
                OnboardingView(store: store)
                    .safeAreaPadding(insets)
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(Color.black)
                    .ignoresSafeArea()
            }
        }
    }

    // Round 3: App Review's demo (DemoMode) as the reviewer sees it: Home, the Unreel tab, and a change
    // waiting its 48 hours. The demo is closed after.
    func testDemoMode() async throws {
        let demo = DemoMode.shared
        demo.open()
        defer { demo.exit() }
        try await snapshot("demo-home") { DemoModeView() }
        try await snapshot("demo-unreel-tab", fullLength: true) { DemoUnreelView() }
        demo.startWaiting(.turnOn(.reelsInDMs))
        try await snapshot("demo-unreel-waiting") { DemoUnreelView() }
    }

    // D4.2: the question with nothing chosen and with 2 hours, and the number for 1 hour, 2 hours and 4 hours
    // or more (after its count-up). The answer goes through Onboarding's own answer(_:), which keeps it in
    // the app's defaults, so the one there before is put back, with the step.
    func testOnboardingQuestion() async throws {
        let store = try appStore
        let onboarding = Onboarding.shared
        let before = (step: onboarding.step, answer: onboarding.dailyTime)
        defer {
            onboarding.setStepForSnapshots(before.step)
            onboarding.answer(before.answer)
        }
        onboarding.setStepForSnapshots(.time)
        for (name, answer) in [("onb-time", nil), ("onb-time-2h", DailyTime.twoHours)] as [(String, DailyTime?)] {
            onboarding.answer(answer)
            try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
        }
        onboarding.setStepForSnapshots(.number)
        for (name, answer) in [("onb-number-1h", DailyTime.oneHour), ("onb-number-2h", .twoHours), ("onb-number-4h", .fourHoursOrMore)] {
            onboarding.answer(answer)
            try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
        }
    }

    // D4.4: the end of onboarding, the paywall step once a plan is active ("Here's what you chose", Open my
    // Feed): a lifetime purchase in the run's local StoreKit session, made before the step is shown and
    // cleared after it's left. Protection on since today (day 1) through Protection.setSnapshotState; without
    // and with a PIN (through PINLock's own rules, removed again afterwards); without and with an answer to
    // the time question (2 hours, through Onboarding's answer(_:)). Everything is put back.
    func testOnboardingEnd() async throws {
        try skipUnlessWanted("onb-end")
        let store = try appStore
        let session = try XCTUnwrap(Self.storeKitSession)
        let onboarding = Onboarding.shared
        let pinLock = PINLock.shared
        guard !pinLock.isSet else {
            throw XCTSkip("A PIN is already set in this simulator; not touching it.")
        }
        let before = (step: onboarding.step, answer: onboarding.dailyTime)
        session.clearTransactions()
        try await session.buyProduct(identifier: ProductID.lifetime)
        try await waitForEntitlement(true)
        defer {
            onboarding.setStepForSnapshots(before.step)
            onboarding.answer(before.answer)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
            if pinLock.isSet {
                pinLock.remove()
            }
        }
        Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: 1))
        onboarding.setStepForSnapshots(.paywall)
        for hasPIN in [false, true] {
            if hasPIN {
                await pinLock.set("2580")
            }
            for answer in [nil, .twoHours] as [DailyTime?] {
                onboarding.answer(answer)
                let name = "onb-end" + (hasPIN ? "-pin" : "") + (answer == nil ? "" : "-answered")
                try await snapshot(name, fullLength: true) { OnboardingView(store: store) }
            }
        }
        session.clearTransactions()
        try await waitForEntitlement(false)
        Purchases.shared.dismissEndedNotice()
    }

    // D4.4: the first run's tips. The simulator has no logged-in feed, so they're drawn over a stand-in for
    // the browser: Instagram's background as the feed and the real tab bar, so the cut-outs land on the
    // real tabs. Through CoachMarks.setForSnapshots, which saves nothing; put back after.
    func testCoachMarks() async throws {
        let coachMarks = CoachMarks.shared
        let before = coachMarks.current
        defer { coachMarks.setForSnapshots(before) }
        for mark in CoachMarks.Mark.allCases {
            coachMarks.setForSnapshots(mark)
            try await snapshot("coach-\(mark)") {
                ZStack(alignment: .bottom) {
                    Color(uiColor: .instagramBackground)
                        .ignoresSafeArea()
                        .coachMarkTarget(.feed)
                    InstagramTabBar(tabs: BrowserStore.Tab.allCases, selectedTab: .home, showsUnreel: false,
                                    messagesBadge: .none, onSelectUnreel: {}) { _ in }
                }
                .coachMarks(isShown: true)
            }
        }
    }

    func testPaywall() async throws {
        try await snapshot("paywall", fullLength: true) { PaywallView() }
        try await saveStoreKitState("paywall")
    }

    // The paywall when lifetime is already owned (owner, 2026-11-15): "You already own this" on Lifetime,
    // its button off, Restore Purchases still there. A lifetime purchase in the run's local StoreKit session,
    // cleared after.
    func testPaywallOwned() async throws {
        try skipUnlessWanted("paywall-owned")
        let session = try XCTUnwrap(Self.storeKitSession)
        session.clearTransactions()
        try await session.buyProduct(identifier: ProductID.lifetime)
        try await waitForEntitlement(true)
        defer { Purchases.shared.dismissEndedNotice() }
        try await snapshot("paywall-owned", fullLength: true) { PaywallView() }
        session.clearTransactions()
        try await waitForEntitlement(false)
    }

    // D8: the message over Instagram's page when it didn't load for lack of a connection, over the
    // loading skeleton as when the first load fails.
    func testOfflineNotice() async throws {
        try await snapshot("offline-notice") {
            ZStack {
                PageSkeleton()
                Color.clear
                    .overlay {
                        OfflineNotice {}
                            .padding(.horizontal, Theme.Space.l)
                    }
            }
        }
    }

    func testPINChoose() async throws {
        try await snapshot("pin-choose", fullLength: true) { PINEntryView(purpose: .choose) }
    }

    func testUnreelTab() async throws {
        let store = try appStore
        try await snapshot("unreel-tab") { UnreelView(store: store) }
    }

    // The Unreel tab's sheet: the demo on Instagram and on With Unreel, and how it works.
    func testHowUnreelWorks() async throws {
        defer {
            FeedDemo.startsFilteredForSnapshots = false
            PhoneFeedMock.demoScrollForSnapshots = nil
        }
        for (name, isFiltered) in [("how-unreel-works", false), ("how-unreel-works-unreel", true)] {
            FeedDemo.startsFilteredForSnapshots = isFiltered
            PhoneFeedMock.demoScrollForSnapshots = isFiltered ? .top : .firstReel
            try await snapshot(name, fullLength: true) { HowUnreelWorksView() }
        }
        FeedDemo.startsFilteredForSnapshots = false
        try await snapshot("how-unreel-works-how", fullLength: true) { HowUnreelWorksView(screen: .howItWorks) }
    }

    // MARK: - States

    // Without the Instagram app (owner, 2026-11-15): onboarding's Screen Time step once access is allowed
    // (no app to pick), the Unreel tab set up without it, the same tab once Instagram is installed, and the
    // sheet that sets up the automation then. Through Protection.setSnapshotState (Screen Time approved),
    // Protection.setWithoutAppForSnapshots and Redirect.isInstagramInstalledForSnapshots; put back after.
    func testWithoutInstagramApp() async throws {
        let store = try appStore
        let onboarding = Onboarding.shared
        let before = onboarding.step
        defer {
            onboarding.setStepForSnapshots(before)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
            Protection.shared.setWithoutAppForSnapshots(nil)
            Redirect.shared.stopWatching()
        }
        Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: 3))
        Protection.shared.setWithoutAppForSnapshots(true)
        Redirect.isInstagramInstalledForSnapshots = false
        onboarding.setStepForSnapshots(.screenTime)
        try await snapshot("no-app-onb-screen-time", fullLength: true) { OnboardingView(store: store) }
        try await snapshot("no-app-unreel-tab", fullLength: true) { UnreelView(store: store) }
        Redirect.isInstagramInstalledForSnapshots = true
        try await snapshot("no-app-unreel-tab-installed", fullLength: true) { UnreelView(store: store) }
        try await snapshot("no-app-automation-setup", fullLength: true) { AutomationSetupView() }
    }

    // Protection on with a 1, 7, 30 and 100-day streak (the day it turned on is day 1): the milestone glow
    // shows at 7, 30 and 100, not at 1. D5: it shows on the day the milestone was first shown, set here as
    // today through Milestones.setForSnapshots (nothing saved; put back after). The others only change the
    // hero, so only the 7-day one is shot at full length.
    func testUnreelTabStreaks() async throws {
        let store = try appStore
        let before = Milestones.shared.record
        defer {
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
            Milestones.shared.setForSnapshots(before)
        }
        for days in [1, 7, 30, 100] {
            let start = Self.streakStart(days: days)
            Protection.shared.setSnapshotState(status: .on, protectedSince: start)
            XCTAssertEqual(Protection.shared.streakDays, days)
            let shownToday = MilestoneRule.days.contains(days)
                ? MilestoneRule.recording(days, on: LocalDay(.now, calendar: .current), streakStart: start, record: nil)
                : nil
            Milestones.shared.setForSnapshots(shownToday)
            try await snapshot("unreel-tab-on-\(days)d", fullLength: days == 7) { UnreelView(store: store) }
        }
    }

    // D5: each milestone's moment as it shows, a sheet over the Unreel tab, with protection on for that many
    // days (Protection.setSnapshotState, put back after). The sheet's onAppear marks nothing here.
    func testMilestones() async throws {
        let store = try appStore
        defer { Protection.shared.setSnapshotState(status: nil, protectedSince: nil) }
        for days in MilestoneRule.days {
            Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: days))
            try await snapshot("d5-milestone-\(days)") {
                UnreelView(store: store)
                    .sheet(isPresented: .constant(true)) {
                        MilestoneSheet(days: days)
                    }
            }
        }
    }

    // The App Store's feed frame (owner, 2026-11-15): the demo's feed alone as a phone screen, Instagram's
    // scrolled to the drummer Reel and the same feed with Unreel. The mock without its frame
    // (PhoneFeedMock.isBareForSnapshots) at its own size, with a status bar's room above it, at the window's
    // top left; .github/scripts/store_screenshots.py crops it (FEED_POINTS). Put back after.
    static let storeFeedStatusBar: CGFloat = 24
    static let storeFeedHeight: CGFloat = 478

    func testStoreFeed() async throws {
        defer {
            PhoneFeedMock.isBareForSnapshots = false
            PhoneFeedMock.demoScrollForSnapshots = nil
        }
        PhoneFeedMock.isBareForSnapshots = true
        let width = PhoneFeedMock.screenWidthForSnapshots
        for (name, isFiltered) in [("store-feed-instagram", false), ("store-feed-unreel", true)] {
            PhoneFeedMock.demoScrollForSnapshots = isFiltered ? .top : .firstReel
            try await snapshot(name) {
                VStack(spacing: 0) {
                    Theme.card
                        .frame(height: Self.storeFeedStatusBar)
                    PhoneFeedMock(mode: .demo(isFiltered: isFiltered),
                                  screenHeight: Self.storeFeedHeight - Self.storeFeedStatusBar)
                }
                .frame(width: width, height: Self.storeFeedHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.background)
                .ignoresSafeArea()
            }
        }
    }

    // The App Store's Unreel tab frames (owner, 2026-11-15): protection on for 7 days with that milestone's
    // glow and modest counts hidden today (37 Reels, 12 suggested), and the tab starting at the Home feed
    // label (UnreelView.startsAtHomeFeedForSnapshots). Everything is put back after.
    func testStoreUnreelTab() async throws {
        let store = try appStore
        let milestonesBefore = Milestones.shared.record
        defer {
            UnreelView.startsAtHomeFeedForSnapshots = false
            HiddenToday.shared.setForSnapshots(nil)
            Milestones.shared.setForSnapshots(milestonesBefore)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
        }
        let start = Self.streakStart(days: 7)
        let today = LocalDay(.now, calendar: .current)
        Protection.shared.setSnapshotState(status: .on, protectedSince: start)
        Milestones.shared.setForSnapshots(MilestoneRule.recording(7, on: today, streakStart: start, record: nil))
        HiddenToday.shared.setForSnapshots(HiddenDay(day: HiddenDay.key(for: .now, calendar: .current), reels: 37, suggested: 12))
        try await snapshot("store-unreel-tab") { UnreelView(store: store) }
        UnreelView.startsAtHomeFeedForSnapshots = true
        try await snapshot("store-home-feed") { UnreelView(store: store) }
    }

    // A less strict change waiting its 48 hours without the PIN: about 47 hours left, and about 5 minutes.
    func testUnreelTabPending() async throws {
        let store = try appStore
        defer {
            PendingChanges.shared.setForSnapshots(nil)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
        }
        Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: 7))
        for (name, elapsed) in [("47h", 3_600.0), ("5min", PendingChanges.delay - 300)] {
            PendingChanges.shared.setForSnapshots([Self.pending(.turnOn(.reelsInDMs), elapsed: elapsed)])
            try await snapshot("unreel-tab-pending-\(name)", fullLength: true) { UnreelView(store: store) }
        }
    }

    // "Stop protection" without the PIN: the pill says "Stopping in …" for about 47 hours.
    func testUnreelTabStopping() async throws {
        let store = try appStore
        defer {
            PendingChanges.shared.setForSnapshots(nil)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
        }
        Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: 7))
        PendingChanges.shared.setForSnapshots([Self.pending(.stopProtection, elapsed: 3_600)])
        try await snapshot("unreel-tab-stopping", fullLength: true) { UnreelView(store: store) }
    }

    // Today's stats in the hero (owner, 2026-11-11): large numbers, and a small one next to a zero. Protection
    // on for 12 days (no milestone glow), the counts only in memory (HiddenToday.setForSnapshots).
    func testUnreelTabHiddenToday() async throws {
        let store = try appStore
        defer {
            HiddenToday.shared.setForSnapshots(nil)
            Protection.shared.setSnapshotState(status: nil, protectedSince: nil)
        }
        Protection.shared.setSnapshotState(status: .on, protectedSince: Self.streakStart(days: 12))
        let today = HiddenDay.key(for: .now, calendar: .current)
        for (name, reels, suggested) in [("unreel-tab-hidden-today", 101, 19), ("unreel-tab-hidden-today-1-0", 1, 0)] {
            HiddenToday.shared.setForSnapshots(HiddenDay(day: today, reels: reels, suggested: suggested))
            try await snapshot(name) { UnreelView(store: store) }
        }
    }

    // "Protection is off" (Screen Time access lost) and the ended trial, on a milestone day: a red dot and
    // no glow. "off" and "no-entitlement" keep the days, as while the end isn't definite (Screen Time "not
    // determined", the entitlement only from the cache); "off-denied" is Screen Time's definite "denied",
    // after which the streak was reset (Protection.updateStreak), so 0.
    func testUnreelTabOff() async throws {
        let store = try appStore
        defer { Protection.shared.setSnapshotState(status: nil, protectedSince: nil) }
        let states: [(String, Protection.Status, Date?)] = [
            ("off", .off, Self.streakStart(days: 7)),
            ("off-denied", .off, nil),
            ("no-entitlement", .noEntitlement, Self.streakStart(days: 7)),
        ]
        for (name, status, protectedSince) in states {
            Protection.shared.setSnapshotState(status: status, protectedSince: protectedSince)
            if protectedSince == nil {
                XCTAssertEqual(Protection.shared.streakDays, 0)
            }
            try await snapshot("unreel-tab-\(name)") { UnreelView(store: store) }
        }
    }

    // 5 wrong PINs: the keypad is off for an hour, with its countdown. Through PINLock's own rules; the
    // PIN is removed again afterwards.
    func testPINLocked() async throws {
        try skipUnlessWanted("pin-locked")
        let pinLock = PINLock.shared
        guard !pinLock.isSet else {
            throw XCTSkip("A PIN is already set in this simulator; not touching it.")
        }
        await pinLock.set("2580")
        defer { pinLock.remove() }
        for _ in 0..<PINRecord.maxAttempts {
            _ = await pinLock.check("0000")
        }
        XCTAssertNotNil(pinLock.record?.lockRemaining(at: TrustedClock.shared.reading), "PIN entry isn't locked")
        try await snapshot("pin-locked", fullLength: true) { PINEntryView(purpose: .allow(.stopProtection)) }
    }

    // A trial that ended without a purchase, the real way: the run's local StoreKit session buys the
    // yearly trial and expires it. Purchases then shows its one-time notice, and the trial is used, so
    // the button offers the plan without one.
    func testPaywallTrialEnded() async throws {
        try skipUnlessWanted("paywall-trial-ended")
        let session = try XCTUnwrap(Self.storeKitSession)
        session.clearTransactions()
        defer {
            session.clearTransactions()
            Purchases.shared.dismissEndedNotice()
        }
        try await session.buyProduct(identifier: ProductID.yearly)
        try await waitForEntitlement(true)
        try session.expireSubscription(productIdentifier: ProductID.yearly)
        try await waitForEntitlement(false)
        XCTAssertTrue(Purchases.shared.isEndedNoticeShown, "No ended notice after the trial expired")
        try await snapshot("paywall-trial-ended", fullLength: true) { PaywallView() }
        try await saveStoreKitState("paywall-trial-ended")
    }

    // MARK: - States: helpers

    // SNAPSHOT_ONLY: only the screens whose names contain it, or any of its comma-separated parts
    // ("unreel-tab,paywall").
    private func isWanted(_ name: String) -> Bool {
        let parts = only.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return parts.isEmpty || parts.contains { name.contains($0) }
    }

    // For the tests that set up a state first (a PIN, a StoreKit purchase): skip it when its screen isn't wanted.
    private func skipUnlessWanted(_ name: String) throws {
        guard isWanted(name) else {
            throw XCTSkip("Not in SNAPSHOT_ONLY (\(only)).")
        }
    }

    private static func streakStart(days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -(days - 1), to: .now) ?? .now
    }

    // Started `elapsed` seconds ago by the uptime clock, the 48 hours' own.
    private static func pending(_ change: LessStrictChange, elapsed: TimeInterval) -> PendingChanges.Pending {
        let start = ClockReading(uptime: TrustedClock.uptime - elapsed, server: nil)
        return PendingChanges.Pending(change: change, countdown: TrustedCountdown(duration: PendingChanges.delay, at: start))
    }

    // What StoreKit said when the paywall was drawn, next to its pictures (<screen>__<lang>-storekit.txt;
    // the contact sheets take only PNGs): the trial wording depends on it.
    private func saveStoreKitState(_ name: String) async throws {
        let purchases = Purchases.shared
        let askedAgain = await purchases.products[ProductID.yearly]?.subscription?.isEligibleForIntroOffer
        let lines = [
            "isTrialEligible (what the paywall uses): " + (purchases.isTrialEligible.map { "\($0)" } ?? "nil (not known)"),
            "isEligibleForIntroOffer asked again now: " + (askedAgain.map { "\($0)" } ?? "no yearly product"),
            "trialDays(for: .yearly): " + (purchases.trialDays(for: .yearly).map { "\($0)" } ?? "nil"),
            "entitlement: " + (purchases.entitlement?.logDescription ?? "unknown") + ", ended notice: \(purchases.isEndedNoticeShown)",
            "products loaded: \(purchases.products.count) of \(ProductID.all.count)",
        ]
        let file = outputDirectory.appendingPathComponent("\(name)__\(language)-storekit.txt")
        try (lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    // StoreKit's local session can take a moment to show a change in the current entitlements. Up to 20 s
    // (D8: run 43748869977 failed once in its German pass, most likely here when it waited only 5 s).
    private func waitForEntitlement(_ entitled: Bool) async throws {
        for _ in 0..<80 {
            await Purchases.shared.refresh("snapshot test")
            if Purchases.shared.isEntitled == entitled {
                return
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("The entitlement never became \(entitled)")
    }

    // MARK: - Drawing

    // Every variant's window stays until the screen is done: an alert on one (the trial-ended notice)
    // must not be dismissed by tearing its window down before the next variant is drawn.
    // `check` looks at the drawn view before its picture is saved (testLoginStepSizes).
    private func snapshot<Content: View>(_ name: String, fullLength: Bool = false,
                                         check: ((UIView) throws -> Void)? = nil,
                                         @ViewBuilder _ content: () -> Content) async throws {
        guard isWanted(name) else { return }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        var windows: [UIWindow] = []
        for variant in variants {
            let host = UIHostingController(rootView: content().environment(\.dynamicTypeSize, variant.typeSize))
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .alert + 1
            window.overrideUserInterfaceStyle = variant.style
            window.rootViewController = host
            window.makeKeyAndVisible()
            windows.append(window)

            // Lets SwiftUI lay out, load images and finish entrance animations.
            try await Task.sleep(for: .seconds(1.5))
            try check?(host.view)
            try save(window, name, variant)

            if fullLength, let scrollView = Self.mainScrollView(in: host.view) {
                try await savePages(window, scrollView, name, variant)
            }
            window.isHidden = true
        }
        withExtendedLifetime(windows) {}
    }

    // One screen further each time (with a little overlap), the last one at the very bottom.
    // These pictures don't show the inline title's bar as it is: drawHierarchy doesn't draw the system's
    // blur under it, so the content under "Unreel" looks sharp here. On a device it's blurred, as on the
    // owner's iPhone (iOS 27.2, build 88: Fixtures/logs/unreel-tab-setup-build88.png).
    private func savePages(_ window: UIWindow, _ scrollView: UIScrollView, _ name: String, _ variant: Variant) async throws {
        var page = 2
        while page <= Self.maxPages {
            let inset = scrollView.adjustedContentInset
            let bottom = scrollView.contentSize.height + inset.bottom - scrollView.bounds.height
            let offset = scrollView.contentOffset.y
            guard bottom - offset > 1 else { return }
            let visible = scrollView.bounds.height - inset.top - inset.bottom
            let next = min(offset + max(visible - 48, 100), bottom)
            scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: next), animated: false)
            // The large title collapses and SwiftUI lays out what scrolled in.
            try await Task.sleep(for: .milliseconds(500))
            try save(window, "\(name)-p\(page)", variant)
            page += 1
        }
    }

    // SwiftUI's ScrollView is a UIScrollView underneath; the page's own one is the tallest of those on
    // screen (a pager keeps its neighbor pages off to the side, D4.1's welcome).
    private static func mainScrollView(in view: UIView) -> UIScrollView? {
        var scrollViews: [UIScrollView] = []
        var queue = [view]
        while let next = queue.popLast() {
            if let scrollView = next as? UIScrollView {
                scrollViews.append(scrollView)
            }
            queue.append(contentsOf: next.subviews)
        }
        let onScreen = scrollViews.filter { scrollView in
            guard let window = scrollView.window else { return false }
            let frame = scrollView.convert(scrollView.bounds, to: window)
            return window.bounds.contains(CGPoint(x: frame.midX, y: frame.midY))
        }
        return onScreen.max { $0.contentSize.height < $1.contentSize.height }
    }

    private func save(_ window: UIWindow, _ name: String, _ variant: Variant) throws {
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }

        let data = try XCTUnwrap(image.pngData())
        let file = outputDirectory.appendingPathComponent("\(name)__\(language)-\(variant.name).png")
        try data.write(to: file)

        let attachment = XCTAttachment(image: image)
        attachment.name = "\(name)__\(language)-\(variant.name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
