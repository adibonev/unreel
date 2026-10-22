import Observation
import SwiftUI
import UIKit

// UIKit lifecycle so the diagnostics host mode can run the web view with no SwiftUI at all.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private let webViewStore = WebViewStore()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.backgroundColor = .systemBackground

        if Diagnostics.hostMode == .uiKitRoot {
            let viewController = WebViewController(webView: webViewStore.webView, isPageVisible: webViewStore.isPageVisible)
            window.rootViewController = viewController
            // isPageVisible only ever changes once, from false to true.
            withObservationTracking {
                _ = webViewStore.isPageVisible
            } onChange: { [webViewStore] in
                Task { @MainActor in
                    viewController.setPageVisible(webViewStore.isPageVisible)
                }
            }
        } else {
            window.rootViewController = UIHostingController(rootView: ContentView(webViewStore: webViewStore))
        }

        window.makeKeyAndVisible()
        self.window = window
    }
}
