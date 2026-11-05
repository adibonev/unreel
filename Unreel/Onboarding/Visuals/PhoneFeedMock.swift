import SwiftUI

// The welcome picture: a small phone with a story row and friends' photo posts that stay, and a Reel
// between them that is crossed out and fades away. With Reduce Motion it starts crossed out.
struct PhoneFeedMock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isReelGone = false

    private let storyColors: [Color] = [.orange, .teal, .pink, .indigo, .mint]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(storyColors.indices, id: \.self) { index in
                    Circle()
                        .fill(storyColors[index].gradient.opacity(0.75))
                        .padding(3)
                        .overlay {
                            Circle().strokeBorder(LinearGradient.unreel, lineWidth: 2)
                        }
                        .frame(width: 30, height: 30)
                }
            }
            post(colors: [.teal, .blue])
            reel
            post(colors: [.orange, .yellow])
        }
        .padding(12)
        .frame(width: 210)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 30))
        .overlay {
            RoundedRectangle(cornerRadius: 30)
                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 6)
        }
        .shadow(color: Color.unreelAccent.opacity(0.25), radius: 24, y: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your feed: friends' posts and stories stay, Reels are removed."))
        .task {
            guard !reduceMotion else {
                isReelGone = true
                return
            }
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.smooth(duration: 0.7)) {
                isReelGone = true
            }
        }
    }

    // A friend's photo post: avatar and name, the photo, the action icons.
    private func post(colors: [Color]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(colors[0].opacity(0.6)).frame(width: 14, height: 14)
                Capsule().fill(.secondary.opacity(0.4)).frame(width: 56, height: 6)
            }
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: colors.map { $0.opacity(0.85) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 70)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "photo")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(6)
                }
            HStack(spacing: 8) {
                Image(systemName: "heart")
                Image(systemName: "bubble.right")
                Image(systemName: "paperplane")
            }
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
        }
    }

    // A Reel between the posts, crossed out and fading.
    private var reel: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.secondary.opacity(0.25))
            .frame(height: 44)
            .overlay {
                Image(systemName: "play.rectangle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .overlay {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.red)
                    .scaleEffect(isReelGone ? 1 : 0.4)
                    .opacity(isReelGone ? 1 : 0)
            }
            .opacity(isReelGone ? 0.35 : 1)
            .scaleEffect(isReelGone ? 0.92 : 1)
    }
}
