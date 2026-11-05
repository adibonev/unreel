import SwiftUI

// The welcome picture: a phone showing an Instagram-like feed (invented accounts): stories with
// gradient rings, then a Reel that gets a red "removed" mark and collapses out of the feed, so the
// friends' photo posts move up. With Reduce Motion the Reel is shown already marked removed.
struct PhoneFeedMock: View {
    private enum ReelState {
        case shown
        case removed
        case collapsed
    }

    private struct Story {
        let name: String
        let photo: String
        let colors: [Color]
        let symbol: String
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reelState = ReelState.shown

    private static let width: CGFloat = 220
    // Instagram-style story ring: yellow → orange → pink → purple.
    private static let storyRing = LinearGradient(colors: [.yellow, .orange, .pink, .purple], startPoint: .bottomLeading, endPoint: .topTrailing)

    private let stories = [
        Story(name: "maya.k", photo: "MockAvatar1", colors: [.orange, .pink], symbol: "person.fill"),
        Story(name: "tom_r", photo: "MockAvatar2", colors: [.teal, .blue], symbol: "person.fill"),
        Story(name: "lena.v", photo: "MockAvatar3", colors: [.purple, .indigo], symbol: "person.fill"),
        Story(name: "biscuit", photo: "MockPost3", colors: [.brown, .orange], symbol: "pawprint.fill"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Spacer()
                Image(systemName: "heart")
                Image(systemName: "paperplane")
            }
            .font(.system(size: 12))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            HStack(spacing: 10) {
                ForEach(stories, id: \.name) { story in
                    VStack(spacing: 3) {
                        MockPhoto(name: story.photo, fallback: story.colors, symbol: story.symbol)
                            .frame(width: 34, height: 34)
                            .clipShape(Circle())
                            .padding(2)
                            .background(Color(uiColor: .systemBackground), in: Circle())
                            .padding(2)
                            .background(Self.storyRing, in: Circle())
                        Text(verbatim: story.name)
                            .font(.system(size: 7))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.bottom, 8)
            Divider()
            reel
            post(user: "maya.k", avatar: "MockAvatar1", avatarColors: [.orange, .pink], photo: "MockPost1",
                 photoColors: [.teal, .blue], symbol: "mountain.2.fill", likedBy: "tom_r", likes: 128)
            post(user: "tom_r", avatar: "MockAvatar2", avatarColors: [.teal, .blue], photo: "MockPost2",
                 photoColors: [.orange, .yellow], symbol: "fork.knife", likedBy: "lena.v", likes: 54)
        }
        .frame(width: Self.width, height: 440, alignment: .top)
        .clipped()
        .background(Color(uiColor: .systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .padding(6)
        .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 36))
        .overlay {
            RoundedRectangle(cornerRadius: 36)
                .strokeBorder(Color.primary.opacity(0.12))
        }
        .shadow(color: Color.unreelAccent.opacity(0.3), radius: 24, y: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your feed: friends' posts and stories stay, Reels are removed."))
        .task {
            guard !reduceMotion else {
                reelState = .removed
                return
            }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.smooth(duration: 0.4)) {
                reelState = .removed
            }
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.smooth(duration: 0.6)) {
                reelState = .collapsed
            }
        }
    }

    // A Reel: a vertical 9:16 video frame with the play glyph; marked removed in red, then collapsed.
    private var reel: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(LinearGradient(colors: [Color(white: 0.25), Color(white: 0.08)], startPoint: .top, endPoint: .bottom))
            .frame(width: 96, height: 170)
            .overlay {
                Image(systemName: "play.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "play.rectangle.on.rectangle")
                    .font(.system(size: 10))
                    .foregroundStyle(.white)
                    .padding(6)
            }
            .overlay {
                if reelState != .shown {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.red.opacity(0.35))
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.red, lineWidth: 3)
                        VStack(spacing: 4) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.red)
                            Text("Removed")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.red, in: Capsule())
                        }
                    }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(height: reelState == .collapsed ? 0 : nil)
            .opacity(reelState == .collapsed ? 0 : 1)
            .clipped()
    }

    // A friend's square photo post: avatar, name and •••, the photo, heart / comment / share and save,
    // and a "liked by" line.
    private func post(user: String, avatar: String, avatarColors: [Color], photo: String, photoColors: [Color], symbol: String,
                      likedBy: String, likes: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                MockPhoto(name: avatar, fallback: avatarColors, symbol: "person.fill")
                    .frame(width: 20, height: 20)
                    .clipShape(Circle())
                Text(verbatim: user)
                    .font(.system(size: 9, weight: .semibold))
                Spacer()
                Image(systemName: "ellipsis")
                    .font(.system(size: 9))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            MockPhoto(name: photo, fallback: photoColors, symbol: symbol)
                .frame(width: Self.width, height: Self.width)
                .clipped()
            HStack(spacing: 10) {
                Image(systemName: "heart")
                Image(systemName: "bubble.right")
                Image(systemName: "paperplane")
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.system(size: 12))
            .padding(.horizontal, 8)
            .padding(.top, 7)
            Text("Liked by \(likedBy) and \(likes) others")
                .font(.system(size: 8))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
        }
    }
}
