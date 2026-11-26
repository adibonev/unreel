import SwiftUI

// Onboarding's phone: an Instagram-like feed drawn in SwiftUI with real photos and clips (sources in
// Design/feed/CREDITS.md) and invented accounts. Two uses (D4 flow, owner 2026-11-14):
// - The story (the welcome page) loops in about 6 s. The feed scrolls down to a Reel (a clip playing, with
//   a "Reels" label), a "Hidden" chip covers it, it collapses and the next friend's post moves up, then the
//   loop starts over. With Reduce Motion it's one still frame, the Reel already under its chip.
// - The demo (FeedDemo; owner, 2026-11-15) shows Instagram's feed as Instagram shows it: a friend's post, a
//   Reel, a suggested post, another Reel and another friend's post, the Reels full width. The feed scrolls
//   by itself (AutoScroll) and the clips play only while in view. With Unreel the Reels and the suggested
//   post collapse one after another, the friends' posts close the gaps, the Reels tab becomes Unreel's
//   shield as in the app's own tab bar, and the scrolling goes on over the shorter feed. With Reduce Motion
//   nothing scrolls and the two feeds crossfade.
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

    #if DEBUG
    // Where the demo's feed is held in screenshots: at the top, or scrolled to the first Reel.
    enum DemoScroll {
        case top
        case firstReel
    }
    #endif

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
        // A Reel in the feed: full width, 4:5 like the clips.
        static let reelHeight: CGFloat = 275
        // The veil over a hidden Reel, and the dark backdrop of the "Reels" label on a clip.
        static let veil = 0.75
        static let labelBackdrop = 0.55
        // The demo's switch: each post's collapse (a spring) or, with Reduce Motion, the crossfade; the
        // posts go one after another, this far apart; the scrolling holds this long meanwhile.
        static let switchDuration = 0.35
        static let stagger = 0.1
        static let switchHold = 0.6
        // How often the demo checks which clips are in view.
        static let visibilityCheck = 0.25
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

    // The demo's shortest screen (the iPhone SE): the stories and most of a post above the tab bar.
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

    // The demo's friends: one at the top, one at the bottom.
    private static let demoPosts = [
        Post(user: "maya.k", avatar: "FeedBeach", photo: "FeedEiffel", likedBy: "tom_r", likes: 128),
        Post(user: "biscuit", avatar: "FeedDog", photo: "FeedDog", likedBy: "maya.k", likes: 342),
    ]

    // The demo's feed in blocks, top to bottom: the stories, maya.k's post, a Reel, the suggested post,
    // another Reel, biscuit's post. With Unreel the three in the middle collapse, in this order.
    private static let demoBlockCount = 6
    private static let hidableBlocks = [2, 3, 4]
    private static let blockClips = [2: "reel-drummer", 4: "reel-dance"]

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the story holds this moment instead of looping, and the demo's feed holds this place instead of
    // scrolling, so a picture doesn't depend on when it's taken.
    static var storyFrameForSnapshots: StoryFrame?
    static var demoScrollForSnapshots: DemoScroll?
    // The App Store's feed frame (owner, 2026-11-15): the screen alone, without the phone's frame, corners
    // and shadow (the store image draws its own outline), and the screen's width for that picture.
    static var isBareForSnapshots = false
    static var screenWidthForSnapshots: CGFloat { Scale.width }
    #endif

    private static var isBare: Bool {
        #if DEBUG
        return isBareForSnapshots
        #else
        return false
        #endif
    }

    let mode: Mode
    let screenHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var storyFrame = StoryFrame.top
    @State private var isStoryFeedShown = true
    // How far the story scrolls: to the Reel's top (the height of what's above it).
    @State private var reelTop: CGFloat = 0
    // The demo: how many of the hidable blocks are collapsed, each block's own height, the height of the
    // screen's feed area, the scrolling, and the clips in view.
    @State private var hiddenBlocks: Int
    @State private var blockHeights = [CGFloat](repeating: 0, count: PhoneFeedMock.demoBlockCount)
    @State private var viewportHeight: CGFloat = 0
    @State private var autoScroll: AutoScroll?
    @State private var clipsInView: Set<String> = []

    init(mode: Mode, screenHeight: CGFloat = Theme.Size.picture) {
        self.mode = mode
        self.screenHeight = screenHeight
        var hidden = 0
        if case .demo(let isFiltered) = mode, isFiltered {
            hidden = Self.hidableBlocks.count
        }
        _hiddenBlocks = State(initialValue: hidden)
    }

    var body: some View {
        screen
            .frame(width: Scale.width, height: screenHeight, alignment: .top)
            .clipped()
            .foregroundStyle(Theme.primary)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Self.isBare ? 0 : Scale.screenRadius, style: .continuous))
            .padding(Self.isBare ? 0 : Scale.bezel)
            .background(Self.isBare ? Color.clear : Theme.deviceFrame,
                        in: RoundedRectangle(cornerRadius: Scale.screenRadius + Scale.bezel, style: .continuous))
            .shadow(color: Self.isBare ? .clear : Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.s)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Your Feed, with friends' posts and Stories and no short videos."))
            .task {
                await playStory()
            }
            .task(id: mode) {
                await playDemo()
            }
            // The page settles the phone's size after measuring: the scrolling goes on over the new screen.
            .onChange(of: viewportHeight) {
                if autoScroll != nil {
                    replan(hold: 0)
                }
            }
    }

    @ViewBuilder
    private var screen: some View {
        switch mode {
        case .story:
            VStack(spacing: 0) {
                // Over the feed, which scrolls under it.
                topBar
                    .background(Theme.card)
                    .zIndex(1)
                // The feed at its own height (longer than the screen), cut off at the screen's bottom.
                storyFeed
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .demo(let isFiltered):
            VStack(spacing: 0) {
                topBar
                demoViewport(isFiltered: isFiltered)
                tabBar(isFiltered: isFiltered)
            }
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

    // The story's Reel: under the "Hidden" chip, then collapsed.
    private var storyReel: some View {
        reelPost(user: "drum.daily", clip: "reel-drummer", isHidden: storyFrame == .hidden || storyFrame == .collapsed)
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

    // The screen's feed area: the feed at its own height, moved by the scrolling and cut off at the area's
    // edges (the top bar and the tab bar stay put).
    private func demoViewport(isFiltered: Bool) -> some View {
        Color.clear
            .overlay(alignment: .top) {
                if reduceMotion {
                    // Nothing scrolls; the two feeds crossfade.
                    ZStack(alignment: .top) {
                        demoPosts(hidden: 0)
                            .opacity(isFiltered ? 0 : 1)
                        demoPosts(hidden: Self.hidableBlocks.count)
                            .opacity(isFiltered ? 1 : 0)
                    }
                    .animation(.easeInOut(duration: Scale.switchDuration), value: isFiltered)
                } else if let offset = snapshotOffset {
                    demoPosts(hidden: hiddenBlocks)
                        .offset(y: -offset)
                } else {
                    // Built once per change, only moved on each frame.
                    let posts = demoPosts(hidden: hiddenBlocks)
                    TimelineView(.animation(paused: autoScroll == nil)) { context in
                        posts
                            .offset(y: -(autoScroll?.offset(at: context.date) ?? 0))
                    }
                }
            }
            .clipped()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
    }

    private var snapshotOffset: CGFloat? {
        #if DEBUG
        switch Self.demoScrollForSnapshots {
        case .top: return 0
        case .firstReel: return blockHeights[0] + blockHeights[1]
        case nil: return nil
        }
        #else
        return nil
        #endif
    }

    // The demo's feed with `hidden` of the hidable blocks collapsed (see hidableBlocks).
    private func demoPosts(hidden: Int) -> some View {
        VStack(spacing: 0) {
            demoBlock(0, hidden: hidden) {
                storyRow
            }
            demoBlock(1, hidden: hidden) {
                post(Self.demoPosts[0])
            }
            demoBlock(2, hidden: hidden) {
                reelPost(user: "drum.daily", clip: "reel-drummer", isPlaying: clipsInView.contains("reel-drummer"))
            }
            demoBlock(3, hidden: hidden) {
                suggestedPost
            }
            demoBlock(4, hidden: hidden) {
                reelPost(user: "dance.daily", clip: "reel-dance", isPlaying: clipsInView.contains("reel-dance"))
            }
            demoBlock(5, hidden: hidden) {
                post(Self.demoPosts[1])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // One block of the demo's feed at its own height (measured, for the scrolling), collapsed when hidden.
    private func demoBlock<Content: View>(_ index: Int, hidden: Int, @ViewBuilder _ content: () -> Content) -> some View {
        let isCollapsed = Self.isCollapsed(index, hidden: hidden)
        return content()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { blockHeights[index] = $0 }
            .frame(height: isCollapsed ? 0 : nil, alignment: .top)
            .opacity(isCollapsed ? 0 : 1)
            .clipped()
    }

    private static func isCollapsed(_ block: Int, hidden: Int) -> Bool {
        hidableBlocks.prefix(hidden).contains(block)
    }

    // A switch: the three posts Unreel hides collapse one after another (or come back in the opposite
    // order) while the scrolling holds, then it goes on over the new feed. Meanwhile and after, the clips
    // play only while their post is in view. Ends with the view, or at the next switch.
    private func playDemo() async {
        guard case .demo(let isFiltered) = mode else { return }
        let target = isFiltered ? Self.hidableBlocks.count : 0
        guard !reduceMotion else {
            hiddenBlocks = target
            return
        }
        if hiddenBlocks != target {
            replan(hidden: target, hold: Scale.switchHold)
            let steps = target > hiddenBlocks ? Array((hiddenBlocks + 1)...target) : Array((target..<hiddenBlocks).reversed())
            for step in steps {
                withAnimation(.spring(duration: Scale.switchDuration)) {
                    hiddenBlocks = step
                }
                try? await Task.sleep(for: .seconds(Scale.stagger))
            }
        }
        while !Task.isCancelled {
            if autoScroll == nil {
                replan(hold: AutoScroll.pauseAtTop)
            }
            let inView = visibleClips(at: autoScroll?.offset(at: .now) ?? 0)
            if inView != clipsInView {
                clipsInView = inView
            }
            try? await Task.sleep(for: .seconds(Scale.visibilityCheck))
        }
    }

    // Scrolling over the feed with `hidden` blocks collapsed, from wherever it is now; nothing until the feed
    // and the screen are measured.
    private func replan(hidden: Int? = nil, hold: Double) {
        guard let range = scrollRange(hidden: hidden ?? hiddenBlocks) else { return }
        let now = Date.now
        autoScroll = AutoScroll(at: now, from: autoScroll?.offset(at: now) ?? 0, range: range, hold: hold)
    }

    private func scrollRange(hidden: Int) -> CGFloat? {
        guard viewportHeight > 0, !blockHeights.contains(0) else { return nil }
        let feedHeight = blockHeights.indices
            .filter { !Self.isCollapsed($0, hidden: hidden) }
            .reduce(CGFloat(0)) { $0 + blockHeights[$1] }
        return max(0, feedHeight - viewportHeight)
    }

    // The clips whose post shows on the screen with the feed scrolled this far.
    private func visibleClips(at offset: CGFloat) -> Set<String> {
        var top: CGFloat = 0
        var clips: Set<String> = []
        for block in blockHeights.indices where !Self.isCollapsed(block, hidden: hiddenBlocks) {
            let bottom = top + blockHeights[block]
            if let clip = Self.blockClips[block], bottom > offset, top < offset + viewportHeight {
                clips.insert(clip)
            }
            top = bottom
        }
        return clips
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

    // A stranger's Reel as Instagram shows it in the feed: the account, the clip full width with the
    // "Reels" label and its play glyph, and the post's icons. The clip plays while `isPlaying`; `isHidden`
    // covers it with the "Hidden" chip (the story).
    private func reelPost(user: String, clip: String, isPlaying: Bool = true, isHidden: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            postHeader(user: user, avatar: nil)
            ClipView(name: clip, isPlaying: isPlaying)
                .frame(width: Scale.width, height: Scale.reelHeight)
                .overlay(alignment: .topLeading) {
                    Label {
                        Text("Videos")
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
                    if isHidden {
                        hiddenVeil
                            .transition(.opacity)
                    }
                }
            postIcons
                .padding(.bottom, Theme.Space.xs)
        }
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
