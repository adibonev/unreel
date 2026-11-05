import SwiftUI
import UIKit

// A photo in the onboarding mocks: the asset if it's in the catalog (royalty-free photos, see
// docs/CREDITS.md), otherwise a colored gradient with a matching symbol so the mock still reads.
struct MockPhoto: View {
    let name: String
    let fallback: [Color]
    let symbol: String

    var body: some View {
        if let image = UIImage(named: name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            LinearGradient(colors: fallback, startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Image(systemName: symbol)
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.85))
                }
        }
    }
}
