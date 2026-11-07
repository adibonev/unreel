import SwiftUI

// Instagram's app icon in our pictures and the Unreel tab: Meta's official glyph, unmodified, on a white
// rounded tile at about 70% of it, with the same size and corner radius as the Unreel tile beside it.
// Owner, 2026-11-07: the system-rendered icon from the Screen Time token, scaled up from the small size
// it draws at, was blurry next to Unreel's tile; the token's Label now appears only at its own size (the
// Unreel tab's selection list). Never bigger than the Unreel tile, and never in place of the word
// "Instagram", which stays plain text.
struct InstagramAppIcon: View {
    let size: CGFloat

    var body: some View {
        Color.white
            .overlay {
                Image("InstagramGlyph")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.15)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}
