import UIKit

// Hidden debug tool until Phase 7 (long-press the tab bar for 2 s): shows how many elements
// each filter rule matches on the current page and shares a structure-only copy of it.
@MainActor
enum FilterDebugTool {
    static func present(for webTab: WebTab) {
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
                title: String(localized: "Close", comment: "Debug tool action; removed before App Store submission."),
                style: .cancel
            ))
            topViewController()?.present(alert, animated: true)
        }
    }

    private static func sharePageStructure(of webTab: WebTab) {
        Task {
            guard let html = await webTab.capturePage() else { return }
            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("unreel-\(webTab.tab.rawValue)-\(Int(Date().timeIntervalSince1970)).html")
            guard (try? html.write(to: fileURL, atomically: true, encoding: .utf8)) != nil else { return }
            topViewController()?.present(UIActivityViewController(activityItems: [fileURL], applicationActivities: nil), animated: true)
        }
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
