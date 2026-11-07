import SwiftUI

// The last picture in "When you open Instagram": a tile-sized feed, story circles over a photo post (no
// Reel), with its name under it like the app tiles beside it.
struct FeedTile: View {
    let size: CGFloat

    var body: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .overlay {
                    VStack(spacing: size * 0.08) {
                        HStack(spacing: size * 0.06) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle()
                                    .strokeBorder(LinearGradient(colors: [.orange, .pink, .purple], startPoint: .bottomLeading, endPoint: .topTrailing),
                                                  lineWidth: max(1, size * 0.025))
                                    .frame(width: size * 0.18, height: size * 0.18)
                            }
                        }
                        RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                            .fill(LinearGradient(colors: [.teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                    .padding(size * 0.14)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                }
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
            Text("Your feed")
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .fixedSize()
        }
    }
}
