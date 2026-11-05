import FamilyControls
import SwiftUI

// Instagram's app icon in our pictures, filling its tile edge to edge like the Unreel tile beside it
// (same size, same corner radius, no frame or outline). Once the user has selected Instagram for
// Screen Time, the system-rendered icon from that token, scaled up from the small size it draws at
// (build 85: tiny in the middle of the tile); before that (or without it), Meta's official glyph,
// unmodified, on a white rounded tile at about 70% of it. Never bigger than the Unreel tile, and never
// in place of the word "Instagram", which stays plain text.
struct InstagramAppIcon: View {
    let size: CGFloat
    // The width the system draws the token's icon at, before scaling.
    @State private var drawnWidth: CGFloat = 0

    var body: some View {
        Group {
            if let token = Protection.shared.selection.applicationTokens.first {
                Label(token)
                    .labelStyle(.iconOnly)
                    .fixedSize()
                    .background {
                        GeometryReader { proxy in
                            Color.clear
                                .onAppear { drawnWidth = proxy.size.width }
                                .onChange(of: proxy.size.width) { _, width in
                                    drawnWidth = width
                                }
                        }
                    }
                    .scaleEffect(drawnWidth > 0 ? size / drawnWidth : 1)
                    .frame(width: size, height: size)
            } else {
                Color.white
                    .overlay {
                        Image("InstagramGlyph")
                            .resizable()
                            .scaledToFit()
                            .padding(size * 0.15)
                    }
                    .frame(width: size, height: size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24))
        .accessibilityHidden(true)
    }
}
