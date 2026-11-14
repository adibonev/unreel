import SwiftUI

// The welcome picture: a phone showing an Instagram-like feed (invented accounts): stories with
// rings, then a Reel that gets a "removed" mark and collapses out of the feed, so the friends' photo
// posts move up. With Reduce Motion the Reel is shown already marked removed. D4.1: in the design
// system's colors (paper, the accent's rings and X, neutral photos; no red, owner 2026-11-14), one soft
// shadow. The welcome page scales it down on short screens (its full size: `size`). Its text has the
// drawing's own sizes; its symbols are held at the default size too, so nothing in it grows with Dynamic
// Type (owner, 2026-11-14).
struct PhoneFeedMock: View {
    private enum ReelState {
        case shown
        case removed
        case collapsed
    }

    private struct Story {
        let name: String
        let photo: String
        let symbol: String
    }

    // The drawing's own scale, not the screen's: a phone two thirds of the screen wide, with its text and
    // icons shrunk to match (a picture, so not Dynamic Type).
    private enum Scale {
        static let width: CGFloat = 220
        static let bezel: CGFloat = 6
        static let screenRadius: CGFloat = 30
        static let small: CGFloat = 8
        static let name: CGFloat = 9
        static let icon: CGFloat = 12
        static let storyAvatar: CGFloat = 34
        static let postAvatar: CGFloat = 20
        static let ring: CGFloat = 2
        static let reelWidth: CGFloat = 96
        static let reelHeight: CGFloat = 170
        static let reelRadius: CGFloat = 10
        // How much of the Reel the "removed" veil hides.
        static let removedVeil = 0.75
    }

    // The whole picture with its frame, unscaled.
    static let size = CGSize(width: Scale.width + Scale.bezel * 2, height: Theme.Size.picture + Scale.bezel * 2)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reelState = ReelState.shown

    private let stories = [
        Story(name: "maya.k", photo: "MockAvatar1", symbol: "person.fill"),
        Story(name: "tom_r", photo: "MockAvatar2", symbol: "person.fill"),
        Story(name: "lena.v", photo: "MockAvatar3", symbol: "person.fill"),
        Story(name: "biscuit", photo: "MockPost3", symbol: "pawprint.fill"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.s) {
                Spacer()
                Image(systemName: "heart")
                Image(systemName: "paperplane")
            }
            .font(.system(size: Scale.icon))
            .padding(.horizontal, Theme.Space.s)
            .padding(.vertical, Theme.Space.xs)
            HStack(spacing: Theme.Space.xs) {
                ForEach(stories, id: \.name) { story in
                    VStack(spacing: Theme.Space.xxs) {
                        MockPhoto(name: story.photo, symbol: story.symbol)
                            .frame(width: Scale.storyAvatar, height: Scale.storyAvatar)
                            .clipShape(Circle())
                            .padding(Scale.ring)
                            .background(Theme.card, in: Circle())
                            .padding(Scale.ring)
                            .background(Theme.mark, in: Circle())
                        Text(verbatim: story.name)
                            .font(.system(size: Scale.small))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.bottom, Theme.Space.xs)
            RowDivider(leading: 0)
            reel
            post(user: "maya.k", avatar: "MockAvatar1", photo: "MockPost1", symbol: "mountain.2.fill", likedBy: "tom_r", likes: 128)
            post(user: "tom_r", avatar: "MockAvatar2", photo: "MockPost2", symbol: "fork.knife", likedBy: "lena.v", likes: 54)
        }
        .foregroundStyle(Theme.primary)
        .frame(width: Scale.width, height: Theme.Size.picture, alignment: .top)
        .clipped()
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Scale.screenRadius, style: .continuous))
        .padding(Scale.bezel)
        .background(Theme.deviceFrame, in: RoundedRectangle(cornerRadius: Scale.screenRadius + Scale.bezel, style: .continuous))
        .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.s)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your feed, with friends' posts and stories and no Reels."))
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
        RoundedRectangle(cornerRadius: Scale.reelRadius, style: .continuous)
            .fill(Theme.secondary)
            .frame(width: Scale.reelWidth, height: Scale.reelHeight)
            .overlay {
                Image(systemName: "play.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.card)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "play.rectangle.on.rectangle")
                    .font(.system(size: Scale.small))
                    .foregroundStyle(Theme.card)
                    .padding(Theme.Space.xs)
            }
            .overlay {
                if reelState != .shown {
                    // A veil in the page's own color over the Reel, the accent's X and a neutral label: the
                    // same picture in light and dark.
                    ZStack {
                        RoundedRectangle(cornerRadius: Scale.reelRadius, style: .continuous)
                            .fill(Theme.card.opacity(Scale.removedVeil))
                        VStack(spacing: Theme.Space.xxs) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Theme.onAccent, Theme.accent)
                            Text("Removed")
                                .font(.system(size: Scale.name, weight: .bold))
                                .foregroundStyle(Theme.primary)
                                .padding(.horizontal, Theme.Space.xs)
                                .padding(.vertical, Scale.ring)
                                .background(Theme.separator, in: Capsule())
                        }
                    }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .padding(.vertical, Theme.Space.s)
            .frame(maxWidth: .infinity)
            .frame(height: reelState == .collapsed ? 0 : nil)
            .opacity(reelState == .collapsed ? 0 : 1)
            .clipped()
    }

    // A friend's square photo post: avatar, name and •••, the photo, heart / comment / share and save,
    // and a "liked by" line.
    private func post(user: String, avatar: String, photo: String, symbol: String, likedBy: String, likes: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                MockPhoto(name: avatar, symbol: "person.fill")
                    .frame(width: Scale.postAvatar, height: Scale.postAvatar)
                    .clipShape(Circle())
                Text(verbatim: user)
                    .font(.system(size: Scale.name, weight: .semibold))
                Spacer()
                Image(systemName: "ellipsis")
                    .font(.system(size: Scale.name))
            }
            .padding(.horizontal, Theme.Space.xs)
            .padding(.vertical, Theme.Space.xs)
            MockPhoto(name: photo, symbol: symbol)
                .frame(width: Scale.width, height: Scale.width)
                .clipped()
            HStack(spacing: Theme.Space.s) {
                Image(systemName: "heart")
                Image(systemName: "bubble.right")
                Image(systemName: "paperplane")
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.system(size: Scale.icon))
            .padding(.horizontal, Theme.Space.xs)
            .padding(.top, Theme.Space.xs)
            Text("Liked by \(likedBy) and \(likes) others")
                .font(.system(size: Scale.small))
                .padding(.horizontal, Theme.Space.xs)
                .padding(.vertical, Theme.Space.xxs)
        }
    }
}
