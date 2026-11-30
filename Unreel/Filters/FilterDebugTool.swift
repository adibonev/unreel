import SwiftUI
import UIKit

// Hidden debug switches until Phase 7; read at launch, so changes apply after a force quit.
enum DebugSwitches {
    #if UNREEL_DEBUG_TOOLS
    private static let defaults = UserDefaults.standard
    #else
    // The submission build (no debug tools, D8): every switch reads off, whatever a TestFlight build of
    // the same app left in UserDefaults (an empty domain nothing writes to).
    private static let defaults = UserDefaults(suiteName: "com.adi.unreel.debug-switches-off") ?? .standard
    #endif

    static var contentRulesOff: Bool {
        get { defaults.bool(forKey: "debug.contentRulesOff") }
        set { defaults.set(newValue, forKey: "debug.contentRulesOff") }
    }

    // CSS and observer rule ids from filters.json.
    static var disabledRules: Set<String> {
        get { Set(defaults.stringArray(forKey: "debug.disabledRules") ?? []) }
        set { defaults.set(Array(newValue), forKey: "debug.disabledRules") }
    }

    static var feedCorrectionOff: Bool {
        get { defaults.bool(forKey: "debug.feedCorrectionOff") }
        set { defaults.set(newValue, forKey: "debug.feedCorrectionOff") }
    }

    static var preloadOff: Bool {
        get { defaults.bool(forKey: "debug.preloadOff") }
        set { defaults.set(newValue, forKey: "debug.preloadOff") }
    }

    // Baseline: the page with none of our filters (only the bottom-nav script the tab bar needs).
    static var allFiltersOff: Bool {
        get { defaults.bool(forKey: "debug.allFiltersOff") }
        set { defaults.set(newValue, forKey: "debug.allFiltersOff") }
    }

    // Frame times, feed progress and our own JS time; off by default so it doesn't perturb normal use.
    static var measurePerformance: Bool {
        get { defaults.bool(forKey: "debug.measurePerformance") }
        set { defaults.set(newValue, forKey: "debug.measurePerformance") }
    }

    static var summary: String {
        [
            allFiltersOff ? "all filters OFF" : nil,
            contentRulesOff ? "content rules OFF" : nil,
            disabledRules.isEmpty ? nil : "rules OFF: " + disabledRules.sorted().joined(separator: ", "),
            feedCorrectionOff ? "following correction OFF" : nil,
            preloadOff ? "preload OFF" : nil,
        ].compactMap { $0 }.joined(separator: "; ").ifEmpty("all filters ON, preload ON")
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}

// Hidden debug tool until Phase 7 (long-press the tab bar for 2 s, or shake the phone): shows what makes
// the page wider than the screen and how many elements each filter rule matches (under the entitlement
// line), shares a structure-only copy of
// the page and the URL log, times the reel route guard, shields or lifts the real Instagram, shows the
// paywall, and turns filter layers off one by one.
// Compiled in only with the debug tools (D8, owner 2026-11-16): never in the submission build.
#if UNREEL_DEBUG_TOOLS
@MainActor
enum FilterDebugTool {
    // Debug tool (until Phase 7; owner, 2026-11-15: in TestFlight like Reset onboarding): the streak's day,
    // the milestones as unseen, and each milestone's moment.
    private static func presentMilestones() {
        let alert = UIAlertController(
            title: String(localized: "Milestones", comment: "Debug tool action; removed before App Store submission."),
            message: nil,
            preferredStyle: .actionSheet
        )
        for days in MilestoneRule.days {
            alert.addAction(UIAlertAction(
                title: String(localized: "Streak day \(days)", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                Protection.shared.setStreakDaysForDebug(days)
            })
        }
        alert.addAction(UIAlertAction(
            title: String(localized: "Mark milestones unseen", comment: "Debug tool action; removed before App Store submission."),
            style: .default
        ) { _ in
            Milestones.shared.markAllUnseen()
        })
        for days in MilestoneRule.days {
            alert.addAction(UIAlertAction(
                title: String(localized: "Preview \(days) days", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                // As it shows, sized to its content; nothing is marked as seen.
                let sheet = UIHostingController(rootView: MilestoneSheet(days: days))
                sheet.sheetPresentationController?.detents = [.medium(), .large()]
                topViewController()?.present(sheet, animated: true)
            })
        }
        alert.addAction(closeAction())
        topViewController()?.present(alert, animated: true)
    }

    static func present(store: BrowserStore) {
        guard let webTab = store.selectedWebTab, let top = topViewController(), !isShowingDebugUI(top) else { return }
        Task {
            let report = await webTab.filterReport()
            let alert = UIAlertController(
                title: String(localized: "Filter debug", comment: "Debug tool title; removed before App Store submission."),
                message: Purchases.shared.debugLine + "\n\n" + report,
                preferredStyle: .actionSheet
            )
            alert.addAction(UIAlertAction(
                title: String(localized: "Share page structure", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                sharePageStructure(of: webTab)
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Share URL log", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                shareURLLog(of: store)
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Share performance report", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                sharePerformanceReport(of: webTab)
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Test reel link", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                Task { await webTab.testReelLinks() }
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Redirect setup", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                topViewController()?.present(UIHostingController(rootView: RedirectView(redirect: .shared)), animated: true)
            })
            // Phase 6a: protection's settings are in the Unreel tab; the shield's debug buttons stay here.
            alert.addAction(UIAlertAction(
                title: String(localized: "Shield now", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                Protection.shared.shieldNow()
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Lift shield", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                Protection.shared.liftShield()
            })
            // Phase 6c: the paywall as a sheet (swipe down to close), whatever the entitlement.
            alert.addAction(UIAlertAction(
                title: String(localized: "Paywall: show now", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                // It closes once a purchase, a restore or a StoreKit update makes an entitlement active.
                let host = UIHostingController(rootView: PaywallView())
                host.rootView = PaywallView(close: { [weak host] in host?.dismiss(animated: true) })
                topViewController()?.present(host, animated: true)
            })
            // The App Review demo video (owner, 2026-11-30): the owner's Apple ID owns lifetime in TestFlight;
            // with this on, lifetime counts as not owned, so the paywall and the purchase sheet can be recorded.
            alert.addAction(UIAlertAction(
                title: Purchases.isLifetimeIgnoredForDebug
                    ? String(localized: "Ignore lifetime (demo): On", comment: "Debug tool action; removed before App Store submission.")
                    : String(localized: "Ignore lifetime (demo): Off", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                let isOn = !Purchases.isLifetimeIgnoredForDebug
                Penalty.defaults?.set(isOn, forKey: Purchases.debugIgnoreLifetimeKey)
                HomeLog.write("debug: ignore lifetime " + (isOn ? "on" : "off"))
                Task {
                    await Purchases.shared.refresh("debug ignore lifetime")
                    // Like a new user: no "your plan ended" message on the paywall.
                    if isOn {
                        Purchases.shared.dismissEndedNotice()
                    }
                }
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Reset onboarding", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                Onboarding.shared.reset()
            })
            // D5: the streak's day, the milestones as unseen, each milestone's moment.
            alert.addAction(UIAlertAction(
                title: String(localized: "Milestones", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                presentMilestones()
            })
            // D4.4: the first run's tips again, over Home.
            alert.addAction(UIAlertAction(
                title: String(localized: "Show tips again", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                CoachMarks.shared.start()
            })
            alert.addAction(UIAlertAction(
                title: String(localized: "Switches", comment: "Debug tool action; removed before App Store submission."),
                style: .default
            ) { _ in
                presentSwitches(store: store)
            })
            alert.addAction(closeAction())
            topViewController()?.present(alert, animated: true)
        }
    }

    private static func presentSwitches(store: BrowserStore) {
        let alert = UIAlertController(
            title: String(localized: "Switches", comment: "Debug tool action; removed before App Store submission."),
            message: String(localized: "Switches apply after you force quit Unreel.", comment: "Debug tool hint; removed before App Store submission."),
            preferredStyle: .actionSheet
        )
        let reopen = { presentSwitches(store: store) }

        addSwitch(to: alert, title: String(localized: "Measure performance", comment: "Debug switch; removed before App Store submission."),
                  isOn: DebugSwitches.measurePerformance) {
            DebugSwitches.measurePerformance.toggle()
            reopen()
        }
        addSwitch(to: alert, title: String(localized: "All filters off", comment: "Debug switch; removed before App Store submission."),
                  isOn: DebugSwitches.allFiltersOff) {
            DebugSwitches.allFiltersOff.toggle()
            reopen()
        }

        addSwitch(to: alert, title: String(localized: "Content rules", comment: "Debug switch; removed before App Store submission."),
                  isOn: !DebugSwitches.contentRulesOff) {
            DebugSwitches.contentRulesOff.toggle()
            reopen()
        }
        for id in store.filters?.ruleIDs ?? [] {
            addSwitch(to: alert, title: id, isOn: !DebugSwitches.disabledRules.contains(id)) {
                DebugSwitches.disabledRules.formSymmetricDifference([id])
                reopen()
            }
        }
        addSwitch(to: alert, title: String(localized: "Following correction", comment: "Debug switch; removed before App Store submission."),
                  isOn: !DebugSwitches.feedCorrectionOff) {
            DebugSwitches.feedCorrectionOff.toggle()
            reopen()
        }
        addSwitch(to: alert, title: String(localized: "Preload tabs", comment: "Debug switch; removed before App Store submission."),
                  isOn: !DebugSwitches.preloadOff) {
            DebugSwitches.preloadOff.toggle()
            reopen()
        }
        alert.addAction(closeAction())
        topViewController()?.present(alert, animated: true)
    }

    private static func addSwitch(to alert: UIAlertController, title: String, isOn: Bool, toggle: @escaping () -> Void) {
        alert.addAction(UIAlertAction(title: (isOn ? "✓ " : "✗ ") + title, style: .default) { _ in toggle() })
    }

    private static func closeAction() -> UIAlertAction {
        UIAlertAction(
            title: String(localized: "Close", comment: "Debug tool action; removed before App Store submission."),
            style: .cancel
        )
    }

    private static func sharePageStructure(of webTab: WebTab) {
        Task {
            guard let html = await webTab.capturePage() else { return }
            share(html, fileName: "unreel-\(webTab.tab.rawValue)-\(Int(Date().timeIntervalSince1970)).html")
        }
    }

    private static func sharePerformanceReport(of webTab: WebTab) {
        Task {
            let report = await webTab.performanceReport()
            share(report, fileName: "unreel-perf-\(webTab.tab.rawValue)-\(Int(Date().timeIntervalSince1970)).txt")
        }
    }

    // This run's lines per tab, then the previous run's (kept in a file, see URLLogFile).
    private static func shareURLLog(of store: BrowserStore) {
        let log = (store.createdWebTabs.map { "== \($0.tab.rawValue) ==\n" + $0.urlLog.joined(separator: "\n") }
            + [URLLogFile.previousRun() ?? "=== previous run: none ==="])
            .joined(separator: "\n\n")
        share(log, fileName: "unreel-urls-\(Int(Date().timeIntervalSince1970)).txt")
    }

    private static func share(_ text: String, fileName: String) {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        guard (try? text.write(to: fileURL, atomically: true, encoding: .utf8)) != nil else { return }
        topViewController()?.present(UIActivityViewController(activityItems: [fileURL], applicationActivities: nil), animated: true)
    }

    private static func isShowingDebugUI(_ viewController: UIViewController) -> Bool {
        viewController is UIAlertController || viewController is UIActivityViewController
    }

    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
#endif
