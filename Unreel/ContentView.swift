import SwiftUI

struct ContentView: View {
    var webViewStore: WebViewStore

    var body: some View {
        InstagramBrowserView(webViewStore: webViewStore)
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
