import SwiftUI

// The last picture in "When you open Instagram": a tile-sized feed, story circles over a photo post (no
// Reel), with its name under it like the app tiles beside it. Drawn in the design system's colors: paper,
// accent rings, a neutral photo. The shares of `size` are the drawing's proportions.
struct FeedTile: View {
    let size: CGFloat

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            RoundedRectangle(cornerRadius: size * Theme.Size.appIconRadius, style: .continuous)
                .fill(Theme.background)
                .overlay {
                    VStack(spacing: size * 0.08) {
                        HStack(spacing: size * 0.06) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle()
                                    .strokeBorder(Theme.mark, lineWidth: max(1, size * 0.025))
                                    .frame(width: size * 0.18, height: size * 0.18)
                            }
                        }
                        RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                            .fill(Theme.separator)
                    }
                    .padding(size * 0.14)
                }
                .frame(width: size, height: size)
                .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.xs, y: Theme.Space.xxs)
            Text("Your feed")
                .font(.footnote)
                .foregroundStyle(Theme.primary)
                .lineLimit(1)
                .fixedSize()
        }
    }
}
