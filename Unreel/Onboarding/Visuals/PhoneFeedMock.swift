import SwiftUI

// Onboarding's phone: an Instagram-like feed drawn in SwiftUI with real photos and clips (sources in
// Design/feed/CREDITS.md) and invented accounts. Two uses (D4 flow, owner 2026-11-14):
// - The story (the welcome page) loops in about 6 s. The feed scrolls down to a Reel (a clip playing, with
//   a "Reels" label), a "Hidden" chip covers it, it collapses and the next friend's post moves up, then the
//   loop starts over. With Reduce Motion it's one still frame, the Reel already under its chip.
// - The demo (FeedDemo) shows Instagram's feed with a row of two Reels and a suggested post above the
//   friends' posts. With Unreel those collapse (a short spring), the friends' posts move up and the Reels
//   tab becomes Unreel's shield, as in the app's own tab bar. With Reduce Motion the two feeds crossfade.
// D4.1: in the design system's colors with one soft shadow. Its text has the drawing's own sizes and its
// symbols are held at the default size, so nothing in it grows with Dynamic Type (owner, 2026-11-14). The
// pages scale it to fit (its full size: `size`).
struct PhoneFeedMock: View {
    enum Mode: Equatable {
        case story
        case demo(isFiltered: Bool)
    }

    // The story's moments, in order.
    enum StoryFrame {
        case top
        case reel
        case hidden
        case collapsed
    }

    private struct Story {
        let user: String
        let avatar: String
    }

    private struct Post: Identifiable {
        let user: String
        let avatar: String
        let photo: String
        let likedBy: String
        let likes: Int

        var id: String { photo }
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
        static let tabIcon: CGFloat = 14
        static let storyAvatar: CGFloat = 34
        static let postAvatar: CGFloat = 20
        static let ring: CGFloat = 2
        // The story's Reel: full width, 4:5 like the clips.
        static let reelHeight: CGFloat = 275
        // The demo's row of two Reels: 4:5 tiles side by side.
        static let reelTileWidth: CGFloat = 100
        static let reelTileHeight: CGFloat = 125
        static let reelTileRadius: CGFloat = 6
        // The veil over a hidden Reel, and the dark backdrop of the "Reels" label on a clip.
        static let veil = 0.75
        static let labelBackdrop = 0.55
        // The demo's collapse (a spring) or, with Reduce Motion, its crossfade.
        static let switchDuration = 0.35
    }

    // The whole picture with its frame, unscaled: with the full screen, or with a screen of another height
    // (the demo's is shorter on short phones, see FeedDemo).
    static let size = frameSize(screenHeight: Theme.Size.picture)

    static func frameSize(screenHeight: CGFloat) -> CGSize {
        CGSize(width: Scale.width + Scale.bezel * 2, height: screenHeight + Scale.bezel * 2)
    }

    // The screen height that makes the whole picture this tall.
    static func screenHeight(frameHeight: CGFloat) -> CGFloat {
        frameHeight - Scale.bezel * 2
    }

    // The demo's shortest screen: the stories, the Reels row and the suggested post's name still show above
    // the tab bar.
    static let shortestDemoScreen: CGFloat = 330

    private static let stories = [
        Story(user: "maya.k", avatar: "FeedBeach"),
        Story(user: "tom_r", avatar: "FeedStreet"),
        Story(user: "lena.v", avatar: "FeedBridge"),
        Story(user: "biscuit", avatar: "FeedDog"),
    ]

    // The story's friends: one above the Reel, two under it.
    private static let storyPosts = [
        Post(user: "maya.k", avatar: "FeedBeach", photo: "FeedEiffel", likedBy: "tom_r", likes: 128),
        Post(user: "biscuit", avatar: "FeedDog", photo: "FeedDog", likedBy: "maya.k", likes: 342),
        Post(user: "tom_r", avatar: "FeedStreet", photo: "FeedPancakes", likedBy: "lena.v", likes: 54),
    ]

    private static let demoPosts = [
        Post(user: "maya.k", avatar: "FeedBeach", photo: "FeedEiffel", likedBy: "tom_r", likes: 128),
        Post(user: "tom_r", avatar: "FeedStreet", photo: "FeedCoffee", likedBy: "lena.v", likes: 54),
        Post(user: "lena.v", avatar: "FeedBridge", photo: "FeedPancakes", likedBy: "maya.k", likes: 87),
    ]

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the story holds this moment instead of looping, so a picture doesn't depend on when it's taken.
    static var storyFrameForSnapshots: StoryFrame?
    #endif

    let mode: Mode
    var screenHeight = Theme.Size.picture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var storyFrame = StoryFrame.top
    @State private var isStoryFeedShown = true
    // How far the story scrolls: to the Reel's top (the height of what's above it).
    @State private var reelTop: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            // Over the feed, which scrolls under it in the story.
            topBar
                .background(Theme.card)
                .zIndex(1)
            // The feed at its own height (longer than the screen), cut off at the screen's bottom.
            Group {
                switch mode {
                case .story: storyFeed
                case .demo(let isFiltered): demoFeed(isFiltered: isFiltered)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: Scale.width, height: screenHeight, alignment: .top)
        .clipped()
        .overlay(alignment: .bottom) {
            switch mode {
            case .story: EmptyView()
            case .demo(let isFiltered): tabBar(isFiltered: isFiltered)
            }
        }
        .foregroundStyle(Theme.primary)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Scale.screenRadius, style: .continuous))
        .padding(Scale.bezel)
        .background(Theme.deviceFrame, in: RoundedRectangle(cornerRadius: Scale.screenRadius + Scale.bezel, style: .continuous))
        .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.s)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your feed, with friends' posts and stories and no Reels."))
        .task {
            await playStory()
        }
    }

    private var topBar: some View {
        HStack(spacing: Theme.Space.s) {
            Spacer()
            Image(systemName: "heart")
            Image(systemName: "paperplane")
        }
        .font(.system(size: Scale.icon))
        .padding(.horizontal, Theme.Space.s)
        .padding(.vertical, Theme.Space.xs)
    }

    private var storyRow: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                ForEach(Self.stories, id: \.user) { story in
                    VStack(spacing: Theme.Space.xxs) {
                        avatar(story.avatar, size: Scale.storyAvatar)
                            .padding(Scale.ring)
                            .background(Theme.card, in: Circle())
                            .padding(Scale.ring)
                            .background(Theme.mark, in: Circle())
                        Text(verbatim: story.user)
                            .font(.system(size: Scale.small))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.bottom, Theme.Space.xs)
            RowDivider(leading: 0)
        }
    }

    // MARK: The story

    private var storyFeed: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                storyRow
                post(Self.storyPosts[0])
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { reelTop = $0 }
            storyReel
            post(Self.storyPosts[1])
            post(Self.storyPosts[2])
        }
        .offset(y: storyFrame == .top ? 0 : -reelTop)
        .opacity(isStoryFeedShown ? 1 : 0)
    }

    // A stranger's Reel: its header, the clip with the "Reels" label, and the post's icons; under the
    // "Hidden" chip, then collapsed.
    private var storyReel: some View {
        VStack(alignment: .leading, spacing: 0) {
            postHeader(user: "drum.daily", avatar: nil)
            ClipView(name: "reel-drummer")
                .frame(width: Scale.width, height: Scale.reelHeight)
                .overlay(alignment: .topLeading) {
                    Label {
                        Text("Reels")
                    } icon: {
                        Image(systemName: "play.rectangle.on.rectangle")
                    }
                    .font(.system(size: Scale.small, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, Theme.Space.xxs)
                    .background(Theme.deviceFrame.opacity(Scale.labelBackdrop), in: Capsule())
                    .padding(Theme.Space.xs)
                }
                .overlay {
                    if storyFrame == .hidden || storyFrame == .collapsed {
                        hiddenVeil
                            .transition(.opacity)
                    }
                }
            postIcons
        }
        .frame(height: storyFrame == .collapsed ? 0 : nil, alignment: .top)
        .opacity(storyFrame == .collapsed ? 0 : 1)
        .clipped()
    }

    // A veil in the screen's own color over the Reel and a neutral chip: the same picture in light and dark.
    private var hiddenVeil: some View {
        ZStack {
            Theme.card.opacity(Scale.veil)
            Label {
                Text("Hidden")
            } icon: {
                Image(systemName: "eye.slash")
            }
            .font(.system(size: Scale.name, weight: .semibold))
            .foregroundStyle(Theme.primary)
            .padding(.horizontal, Theme.Space.xs)
            .padding(.vertical, Theme.Space.xxs)
            .background(Theme.separator, in: Capsule())
        }
    }

    // About 6 s a round: down to the Reel, the Reel plays, the chip, the collapse, a pause, then a fade
    // back to the top. Stops when the page goes (the task ends with the view).
    private func playStory() async {
        guard mode == .story else { return }
        #if DEBUG
        if let frame = Self.storyFrameForSnapshots {
            storyFrame = frame
            return
        }
        #endif
        guard !reduceMotion else {
            storyFrame = .hidden
            return
        }
        while !Task.isCancelled {
            storyFrame = .top
            withAnimation(.easeIn(duration: 0.3)) {
                isStoryFeedShown = true
            }
            try? await Task.sleep(for: .seconds(0.6))
            withAnimation(.easeInOut(duration: 1.6)) {
                storyFrame = .reel
            }
            try? await Task.sleep(for: .seconds(2.8))
            withAnimation(.smooth(duration: 0.3)) {
                storyFrame = .hidden
            }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.spring(duration: 0.5)) {
                storyFrame = .collapsed
            }
            try? await Task.sleep(for: .seconds(1.3))
            withAnimation(.easeOut(duration: 0.3)) {
                isStoryFeedShown = false
            }
            try? await Task.sleep(for: .seconds(0.3))
        }
    }

    // MARK: The demo

    @ViewBuilder
    private func demoFeed(isFiltered: Bool) -> some View {
        if reduceMotion {
            ZStack(alignment: .top) {
                demoPosts(showsHidden: true)
                    .opacity(isFiltered ? 0 : 1)
                demoPosts(showsHidden: false)
                    .opacity(isFiltered ? 1 : 0)
            }
            .animation(.easeInOut(duration: Scale.switchDuration), value: isFiltered)
        } else {
            demoPosts(showsHidden: !isFiltered)
                .animation(.spring(duration: Scale.switchDuration), value: isFiltered)
        }
    }

    private func demoPosts(showsHidden: Bool) -> some View {
        VStack(spacing: 0) {
            storyRow
            if showsHidden {
                reelsRow
                    .transition(.opacity)
                suggestedPost
                    .transition(.opacity)
            }
            ForEach(Self.demoPosts) { post in
                self.post(post)
            }
        }
    }

    // Instagram's row of Reels in the feed: two different clips side by side (owner, 2026-11-15).
    private var reelsRow: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Label {
                Text("Reels")
            } icon: {
                Image(systemName: "play.rectangle.on.rectangle")
            }
            .font(.system(size: Scale.name, weight: .semibold))
            HStack(spacing: Theme.Space.xxs) {
                ForEach(["reel-drummer", "reel-dance"], id: \.self) { clip in
                    ClipView(name: clip)
                        .frame(width: Scale.reelTileWidth, height: Scale.reelTileHeight)
                        .clipShape(RoundedRectangle(cornerRadius: Scale.reelTileRadius, style: .continuous))
                }
            }
        }
        .padding(Theme.Space.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // A post from an account you don't follow: "Suggested for you" under the name, and Follow.
    private var suggestedPost: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The name and "Suggested for you" take the width Follow leaves (Bulgarian's "Последване" is long).
            HStack(spacing: Theme.Space.xs) {
                avatar(nil, size: Scale.postAvatar)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "city.nights")
                        .font(.system(size: Scale.name, weight: .semibold))
                    Text("Suggested for you")
                        .font(.system(size: Scale.small))
                        .foregroundStyle(Theme.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Theme.Space.xxs) {
                    Text("Follow")
                        .font(.system(size: Scale.name, weight: .semibold))
                        .foregroundStyle(Theme.mark)
                    Image(systemName: "ellipsis")
                        .font(.system(size: Scale.name))
                }
                .fixedSize()
            }
            .padding(Theme.Space.xs)
            MockPhoto(name: "FeedCity", symbol: "photo")
                .frame(width: Scale.width, height: Scale.width)
                .clipped()
            postIcons
                .padding(.bottom, Theme.Space.xs)
        }
    }

    // Home, search, Reels, messages and profile; with Unreel, the Reels tab is Unreel's shield.
    private func tabBar(isFiltered: Bool) -> some View {
        HStack(spacing: 0) {
            tabIcon("house.fill")
            tabIcon("magnifyingglass")
            ZStack {
                Image(systemName: "play.square")
                    .opacity(isFiltered ? 0 : 1)
                ShieldMark(height: Scale.tabIcon)
                    .opacity(isFiltered ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            tabIcon("paperplane")
            tabIcon("person.crop.circle")
        }
        .font(.system(size: Scale.tabIcon))
        .padding(.vertical, Theme.Space.xs)
        .padding(.bottom, Theme.Space.xxs)
        .background(Theme.card)
        .overlay(alignment: .top) {
            RowDivider(leading: 0)
        }
        .animation(.easeInOut(duration: Scale.switchDuration), value: isFiltered)
    }

    private func tabIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .frame(maxWidth: .infinity)
    }

    // MARK: Posts

    // A photo in a circle; a stranger (nil) gets a neutral one.
    private func avatar(_ photo: String?, size: CGFloat) -> some View {
        Group {
            if let photo {
                MockPhoto(name: photo, symbol: "person.fill")
            } else {
                Theme.separator
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: size / 2))
                            .foregroundStyle(Theme.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private func postHeader(user: String, avatar photo: String?) -> some View {
        HStack(spacing: Theme.Space.xs) {
            avatar(photo, size: Scale.postAvatar)
            Text(verbatim: user)
                .font(.system(size: Scale.name, weight: .semibold))
            Spacer()
            Image(systemName: "ellipsis")
                .font(.system(size: Scale.name))
        }
        .padding(Theme.Space.xs)
    }

    // Heart, comment, share and save.
    private var postIcons: some View {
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
    }

    // A friend's square photo post: the header, the photo, the icons and a "liked by" line.
    private func post(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            postHeader(user: post.user, avatar: post.avatar)
            MockPhoto(name: post.photo, symbol: "photo")
                .frame(width: Scale.width, height: Scale.width)
                .clipped()
            postIcons
            Text("Liked by \(post.likedBy) and \(post.likes) others")
                .font(.system(size: Scale.small))
                .padding(.horizontal, Theme.Space.xs)
                .padding(.vertical, Theme.Space.xxs)
        }
    }
}
