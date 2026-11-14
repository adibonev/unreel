import WebKit

// Tells the browser when the shared cookie store changes (WKHTTPCookieStoreObserver needs an NSObject).
// The store reads the cookies again itself; nothing here keeps or logs a value.
final class CookieWatch: NSObject, WKHTTPCookieStoreObserver {
    private let onChange: @MainActor () -> Void

    init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
    }

    func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        Task { @MainActor in
            onChange()
        }
    }
}
