import SwiftUI

struct ContentView: View {
    var store: BrowserStore

    var body: some View {
        InstagramBrowserView(store: store)
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
