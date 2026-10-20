import StoreKit
import SwiftUI

/// Phase 0 check screen: proves the build runs and the 3 App Store products load.
struct ContentView: View {
    @State private var products: [Product] = []
    @State private var errorText: String?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            List {
                if let errorText {
                    Text(errorText).foregroundStyle(.red)
                }
                ForEach(products) { product in
                    HStack {
                        Text(product.displayName)
                        Spacer()
                        Text(product.displayPrice).monospacedDigit()
                    }
                }
            }
            .navigationTitle("Unreel")
            .overlay {
                if isLoading { ProgressView() }
            }
        }
        .task { await loadProducts() }
    }

    private func loadProducts() async {
        defer { isLoading = false }
        do {
            products = try await Product.products(for: ProductID.all).sorted { $0.price < $1.price }
            if products.isEmpty {
                errorText = String(localized: "No products found")
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
