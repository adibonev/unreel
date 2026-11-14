import SwiftUI
import UIKit

// A photo in the onboarding mocks: the asset if it's in the catalog (royalty-free photos, see
// docs/CREDITS.md), otherwise a neutral fill with a matching symbol so the mock still reads (D4.1: no
// colored gradients; the pictures stay in the design system's neutrals).
struct MockPhoto: View {
    let name: String
    let symbol: String

    var body: some View {
        if let image = UIImage(named: name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Theme.separator
                .overlay {
                    Image(systemName: symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.secondary)
                }
        }
    }
}
