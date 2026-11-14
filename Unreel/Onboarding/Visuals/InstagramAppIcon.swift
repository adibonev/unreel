import SwiftUI

// Instagram in our pictures (the app tiles, the Shortcuts mock): a one-color camera symbol on a neutral
// tile, like the Unreel tab's row symbols, with the same size and corner radius as the Unreel tile beside
// it (owner, 2026-11-14: no real Instagram icon in the mocks; Unreel's own icon stays). Never in place of
// the word "Instagram", which stays plain text. The share of `size` is the drawing's proportion.
struct InstagramAppIcon: View {
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * Theme.Size.appIconRadius, style: .continuous)
            .fill(Theme.background)
            .overlay {
                Image(systemName: "camera")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(Theme.secondary)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
