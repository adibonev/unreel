import SwiftUI
import UIKit

// UIKit scene lifecycle: SwiftUI App without a scene manifest crashed WKWebView on iOS 27.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    // Before the scene and its first page: protection's web filter may still be on from the last run.
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // The cached entitlement first (protection's status depends on it), and Transaction.updates from launch.
        _ = Purchases.shared
        Protection.shared.turnOffAwayFilterAtLaunch()
        // A fresh install deletes a PIN the Keychain kept from an earlier one.
        _ = PINLock.shared
        // 1.0.1: Meta app events (activation and purchases only; MetaEvents.swift). The SDK starts only
        // once events may go (the EU/EEA's consent, test installs; see MetaEvents).
        MetaEvents.start()
        return true
    }

    // Force quit from the app switcher may skip the background.
    func applicationWillTerminate(_ application: UIApplication) {
        Protection.shared.turnOnAwayFilter("quit")
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    // Not private: the screenshot tests (Tests/ScreenSnapshotTests.swift) draw the Unreel tab with it.
    let store = BrowserStore()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = ShakeWindow(windowScene: windowScene)
        #if UNREEL_DEBUG_TOOLS
        window.onShake = { [store] in
            FilterDebugTool.present(store: store)
        }
        #endif
        window.backgroundColor = .systemBackground
        window.rootViewController = UIHostingController(rootView: ContentView(store: store))
        window.makeKeyAndVisible()
        self.window = window
    }

    // Also called once at launch; only a return from the background can leave your story state
    // outdated (a cold start's Profile preload is fresh).
    private var wasInBackground = false

    func sceneWillEnterForeground(_ scene: UIScene) {
        // First, before any page resumes or reloads.
        // Every time, not only when the filter was on: any tab whose last load it blocked loads again.
        _ = Protection.shared.turnOffAwayFilter("app foreground")
        store.filterDidTurnOff()
        store.logEvent("app foreground")
        store.didReturnToForeground()
        if wasInBackground {
            wasInBackground = false
            store.markOwnStoryStale()
        }
        // Phase 5b: changes whose 48 hours are over, and the stop prompt on every open; again once
        // the server's time is known.
        PendingChanges.shared.appDidOpen()
        // 6c: a subscription may have ended or renewed meanwhile.
        Task {
            await Purchases.shared.refresh("foreground")
        }
        Task {
            if await TrustedClock.shared.syncIfNeeded() {
                PendingChanges.shared.update()
            }
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        Redirect.shared.appDidBecomeActive()
        Protection.shared.refresh()
        PostMode.shared.refresh()
        // By hand: the SDK's automatic events are off (Info.plist). Nothing while it isn't started.
        MetaEvents.activate()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        Redirect.shared.appWillResignActive()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        wasInBackground = true
        store.logEvent("app background")
        Protection.shared.turnOnAwayFilter("app background")
    }
}

// Hidden debug tool trigger that works on every screen, incl. DMs and stories (until Phase 7).
final class ShakeWindow: UIWindow {
    var onShake: (() -> Void)?

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            onShake?()
        }
        super.motionEnded(motion, with: event)
    }
}
