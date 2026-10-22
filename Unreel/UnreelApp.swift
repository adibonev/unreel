import SwiftUI

@main
struct UnreelApp: App {
    @State private var webViewStore = WebViewStore()

    var body: some Scene {
        WindowGroup {
            ContentView(webViewStore: webViewStore)
        }
    }
}
