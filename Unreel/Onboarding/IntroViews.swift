import SwiftUI

// Phase 6b, reworked 2026-11-07 (owner): what the customer gets, before setup starts (four swipeable
// screens: the story, what Unreel hides, what you keep, how it works), and again from the Unreel tab
// ("How Unreel works": the last three). D4.1 (owner, 2026-11-14): in the design system (Theme), like the
// Unreel tab: the title style, cards of rows with neutral symbols, section labels, no gradient.
enum IntroScreen: Int, CaseIterable, Identifiable {
    case story
    case hidden
    case kept
    case howItWorks

    var id: Self { self }
}

// One intro screen: a picture or a title first, then short lines. A plain scroll view that flashes its
// indicator, so a long page (How it works, large text) is seen to go on (build 85: its last footnote
// looked cut).
struct IntroPage: View {
    let screen: IntroScreen
    @ScaledMetric(relativeTo: .body) private var stepSize: CGFloat = Theme.Space.xl
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var markHeight: CGFloat = Theme.Space.m
    // The story page's height and its text's, to fit the phone above the text (see phoneScale).
    @State private var pageHeight: CGFloat = 0
    @State private var storyTextHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                switch screen {
                case .story: story
                case .hidden: hidden
                case .kept: kept
                case .howItWorks: howItWorks
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.m)
            // Room to scroll the last lines clear of the pager's fade (EdgeFade).
            .padding(.bottom, Theme.fadeHeight)
            .entranceEffect()
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
    }

    // On short screens (the iPhone SE) the phone shrinks so the headline and its lines fit above the dots
    // without scrolling (owner, 2026-11-14); never below half its size, so at the largest text sizes the
    // page scrolls instead. Full size until both heights are measured.
    private var phoneScale: CGFloat {
        guard pageHeight > 0, storyTextHeight > 0 else { return 1 }
        let room = pageHeight - Theme.Space.m - Theme.Space.xl - storyTextHeight - Theme.fadeHeight
        return min(1, max(0.5, room / PhoneFeedMock.size.height))
    }

    // Why Unreel exists, over the feed mock where a Reel gets removed.
    private var story: some View {
        VStack(spacing: Theme.Space.xl) {
            PhoneFeedMock()
                .scaleEffect(phoneScale)
                .frame(width: PhoneFeedMock.size.width * phoneScale, height: PhoneFeedMock.size.height * phoneScale)
            VStack(spacing: Theme.Space.s) {
                Text("Lost hours to Reels again?")
                    .font(Theme.title)
                    .foregroundStyle(Theme.primary)
                    .accessibilityAddTraits(.isHeader)
                Text("You open Instagram to see your friends, and twenty minutes later you're watching strangers' videos. Reels are made to keep you there. We made Unreel so you get your friends and your messages without them.")
                    .foregroundStyle(Theme.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { storyTextHeight = $0 }
        }
        .frame(maxWidth: .infinity)
    }

    private var hidden: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            title("What Unreel hides")
            FeatureList(mark: .hidden, items: [
                .init(symbol: "play.rectangle.fill", title: "Reels",
                      detail: "The Reels tab and the Reels in your feed, on profiles and in search."),
                .init(symbol: "square.grid.3x3.fill", title: "Explore",
                      detail: "The grid that keeps loading videos from accounts you don't know."),
                .init(symbol: "person.crop.circle.badge.plus", title: "Suggested posts",
                      detail: "Posts from accounts you don't follow."),
                .init(symbol: "bubble.left.fill", title: "Reels in messages",
                      detail: "Reels friends send you stay closed until you allow them in the Unreel tab."),
            ])
            .themeCard()
        }
    }

    private var kept: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            title("What you keep")
            FeatureList(mark: .kept, items: [
                .init(symbol: "house.fill", title: "Your feed",
                      detail: "People you follow, friends first or newest first."),
                .init(symbol: "circle.dashed", title: "Stories",
                      detail: "Your friends' stories and your own."),
                .init(symbol: "paperplane.fill", title: "Messages",
                      detail: "Your chats, with the unread badge."),
                .init(symbol: "plus.app.fill", title: "Posting",
                      detail: "Share photos and stories."),
                .init(symbol: "magnifyingglass", title: "Search and profiles",
                      detail: "Look people up and open their profiles."),
                .init(symbol: "bell.fill", title: "Notifications",
                      detail: "Instagram keeps sending them."),
            ])
            .themeCard()
            Text("Calls, Live, Repost and music on posts aren't on Instagram's website, so Unreel doesn't have them either.")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.xs)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            title("How it works")
            AppHopVisual()
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                step(1, "Tap Instagram", "On your Home Screen, as always.")
                step(2, "Unreel opens instead", "It takes about a second. A Shortcuts automation does it.")
                step(3, "Instagram without the Reels", "You scroll your feed and chat with friends inside Unreel.")
            }
            // How Unreel keeps you from slipping back: a section like the Unreel tab's, with Unreel's mark.
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                HStack(spacing: Theme.Space.xs) {
                    ShieldMark(height: markHeight)
                    SectionLabel("So you don't slip back")
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, Theme.Space.xs)
                FeatureList(mark: .none, items: [
                    .init(symbol: "lock.fill", title: "The Instagram app locks",
                          detail: "After a minute of use, Screen Time locks it until the automation is back."),
                    .init(symbol: "safari.fill", title: "instagram.com is blocked",
                          detail: "Safari and other browsers can't open it while you're out of Unreel."),
                    .init(symbol: "clock.fill", title: "Changes wait 48 hours",
                          detail: "This covers turning anything back on and stopping protection."),
                    .init(symbol: "key.fill", title: "A PIN skips the wait",
                          detail: "It's optional. Someone you trust keeps it."),
                ])
                .themeCard()
            }
            Text("Unreel is not affiliated with Instagram or Meta.")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, Theme.Space.xs)
        }
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.title)
            .foregroundStyle(Theme.primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    // A numbered step: the number on an accent circle (where the gradient was); at accessibility sizes the
    // circle goes above, so the text gets the width (D4.2).
    private func step(_ number: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.s))
        return layout {
            Text(number.formatted())
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.onAccent)
                .frame(width: stepSize, height: stepSize)
                .background(Theme.accent, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.primary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// The Unreel tab's "How Unreel works": the intro's pages 2–4 again.
struct HowUnreelWorksView: View {
    private static let screens: [IntroScreen] = [.hidden, .kept, .howItWorks]

    @Environment(\.dismiss) private var dismiss
    @State private var screen = IntroScreen.hidden

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Space.s) {
                // The width it's offered (see OnboardingView's welcome).
                GeometryReader { proxy in
                    TabView(selection: $screen) {
                        ForEach(Self.screens) { screen in
                            IntroPage(screen: screen)
                                .tag(screen)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
                .overlay(alignment: .bottom) {
                    EdgeFade()
                }
                PageDots(count: Self.screens.count, current: Self.screens.firstIndex(of: screen) ?? 0)
                    .padding(.bottom, Theme.Space.xs)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(Theme.accent)
    }
}
