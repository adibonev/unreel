import SwiftUI

// Instagram in the Home Screen and Shortcuts mocks (owner, 2026-11-15; AppIconTile, ShortcutsMock): the
// official Instagram Glyph Gradient from Meta's brand pack (InstagramGlyph, Design/instagram-glyph.png),
// unmodified (no recolor, crop or redraw), centered on a white rounded tile at 70% of it, so it has clear
// space around it, with the same size and corner radius as the Unreel tile beside it. Never bigger than
// the Unreel tile, never a standalone badge, and never in place of the word "Instagram", which stays plain
// text. The white tile is Instagram's icon, not our UI, so it's white in dark mode too (Theme.onAccent,
// the design system's white).
struct InstagramAppIcon: View {
    let size: CGFloat

    var body: some View {
        Theme.onAccent
            .overlay {
                Image("InstagramGlyph")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.15)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * Theme.Size.appIconRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}
