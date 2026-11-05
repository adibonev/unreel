import FamilyControls
import SwiftUI

// Instagram's app icon in our pictures. Once the user has selected Instagram for Screen Time, the
// system-rendered icon from that token; before that (or without it), Meta's official glyph,
// unmodified (no recolor, crop, outline or shadow on it), centered on a white rounded tile so it reads
// as an app. Always the same size as the Unreel tile beside it, never bigger, and never in place of
// the word "Instagram", which stays plain text.
struct InstagramAppIcon: View {
    let size: CGFloat

    var body: some View {
        if let token = Protection.shared.selection.applicationTokens.first {
            Label(token)
                .labelStyle(.iconOnly)
                .font(.system(size: size * 0.9))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            RoundedRectangle(cornerRadius: size * 0.24)
                .fill(.white)
                .overlay {
                    Image("InstagramGlyph")
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.18)
                }
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}
