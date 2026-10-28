import UIKit

// Hidden debug switches until Phase 7; read at launch, so changes apply after a force quit.
enum DebugSwitches {
    private static let defaults = UserDefaults.standard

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

    // Experiment: how hidden feed posts are collapsed (D = default, see FilterScript.js). Read at
    // every page start, so a change applies on the next load (pull-to-refresh), no force quit.
    static let collapseVariants = ["A", "B", "C", "D"]
    static var collapseVariant: String {
        // New key in build 47: the build-46 test left "A" stored, and D is now the default.
        get { defaults.string(forKey: "debug.collapseVariant47") ?? "D" }
        set { defaults.set(newValue, forKey: "debug.collapseVariant47") }
    }

    static var summary: String {
        [
            allFiltersOff ? "all filters OFF" : nil,
            contentRulesOff ? "content rules OFF" : nil,
            disabledRules.isEmpty ? nil : "rules OFF: " + disabledRules.sorted().joined(separator: ", "),
            feedCorrectionOff ? "following correction OFF" : nil,
            preloadOff ? "preload OFF" : nil,
            collapseVariant == "D" ? nil : "collapse " + collapseVariant,
        ].compactMap { $0 }.joined(separator: "; ").ifEmpty("all filters ON, preload ON")
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}

// Hidden debug tool until Phase 7 (long-press the tab bar for 2 s, or shake the phone): shows how
// many elements each filter rule matches, shares a structure-only copy of the page and the URL log,
// and turns filter layers off one by one.
@MainActor
enum FilterDebugTool {
    static func present(store: BrowserStore) {
        guard let webTab = store.selectedWebTab, let top = topViewController(), !isShowingDebugUI(top) else { return }
        Task {
            let report = await webTab.filterReport()
            let alert = UIAlertController(
                title: String(localized: "Filter debug", comment: "Debug tool title; removed before App Store submission."),
                message: report,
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
        let variant = DebugSwitches.collapseVariant
        let variants = DebugSwitches.collapseVariants
        let next = variants[((variants.firstIndex(of: variant) ?? 0) + 1) % variants.count]
        alert.addAction(UIAlertAction(
            title: String(localized: "Collapse variant", comment: "Debug switch; removed before App Store submission.") + ": " + variant + " → " + next,
            style: .default
        ) { _ in
            DebugSwitches.collapseVariant = next
            reopen()
        })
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

    private static func shareURLLog(of store: BrowserStore) {
        let log = store.createdWebTabs
            .map { "== \($0.tab.rawValue) ==\n" + $0.urlLog.joined(separator: "\n") }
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
