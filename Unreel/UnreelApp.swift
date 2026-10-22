import SwiftUI
import UIKit

// UIKit scene lifecycle: SwiftUI App without a scene manifest crashed WKWebView on iOS 27.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private let webViewStore = WebViewStore()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.backgroundColor = .systemBackground
        window.rootViewController = UIHostingController(rootView: ContentView(webViewStore: webViewStore))
        window.makeKeyAndVisible()
        self.window = window
    }
}
