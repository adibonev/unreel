import SwiftUI

// Phase 6b, reworked 2026-11-07 (owner): what the customer gets. D4 flow (owner, 2026-11-14): the story
// is the welcome step, the demo and how it works are onboarding steps after the question, and "How Unreel
// works" in the Unreel tab shows the demo and how it works (the "What Unreel hides" and "What you keep"
// pages are gone, the demo shows it). D4.1: in the design system (Theme), like the Unreel tab: the title
// style, cards of rows with neutral symbols, section labels, no gradient.
enum IntroScreen: Int, CaseIterable, Identifiable {
    case story
    case demo
    case howItWorks

    var id: Self { self }
}

// One intro screen: a picture or a title first, then short lines. A plain scroll view that flashes its
// indicator, so a long page (How it works, large text) is seen to go on (build 85: its last footnote
// looked cut).
struct IntroPage: View {
    let screen: IntroScreen
    // The page's height and the story text's, to fit the phone above the text (see phoneScale).
    @State private var pageHeight: CGFloat = 0
    @State private var storyTextHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                switch screen {
                case .story: story
                // What's left of the page under its top padding and above the fade.
                case .demo: FeedDemo(availableHeight: pageHeight - Theme.Space.m - Theme.fadeHeight)
                case .howItWorks: HowItWorks()
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.m)
            // Room to scroll the last lines clear of the fade above the button or the dots (EdgeFade).
            .padding(.bottom, Theme.fadeHeight)
            .entranceEffect()
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
    }

    // On short screens (the iPhone SE) the phone shrinks so the headline and its lines fit above the button
    // without scrolling (owner, 2026-11-14); never below half its size, so at the largest text sizes the
    // page scrolls instead. Full size until both heights are measured.
    private var phoneScale: CGFloat {
        guard pageHeight > 0, storyTextHeight > 0 else { return 1 }
        let room = pageHeight - Theme.Space.m - Theme.Space.xl - storyTextHeight - Theme.fadeHeight
        return min(1, max(0.5, room / PhoneFeedMock.size.height))
    }

    // Why Unreel exists, over the feed mock where a Reel gets hidden.
    private var story: some View {
        VStack(spacing: Theme.Space.xl) {
            PhoneFeedMock(mode: .story)
                .scaleEffect(phoneScale)
                .frame(width: PhoneFeedMock.size.width * phoneScale, height: PhoneFeedMock.size.height * phoneScale)
            VStack(spacing: Theme.Space.s) {
                Text("Lost hours to short videos again?")
                    .font(Theme.title)
                    .foregroundStyle(Theme.primary)
                    .accessibilityAddTraits(.isHeader)
                Text("You open Instagram to see your friends, and twenty minutes later you're watching strangers' videos. That endless feed is made to keep you there. We made Unreel so you get your friends and your messages without it.")
                    .foregroundStyle(Theme.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { storyTextHeight = $0 }
        }
        .frame(maxWidth: .infinity)
    }
}

// How it works: Instagram → Unreel, three numbered steps, how Unreel keeps you from slipping back, what
// Instagram's website doesn't have (moved from the demo, owner 2026-11-15) and the line that Unreel isn't
// Instagram's. Onboarding's step after the demo, and the second page of "How Unreel works".
struct HowItWorks: View {
    @ScaledMetric(relativeTo: .body) private var stepSize: CGFloat = Theme.Space.xl
    @ScaledMetric(relativeTo: .footnote) private var markHeight: CGFloat = Theme.Space.m
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Text("How it works")
                .font(Theme.title)
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            AppHopVisual()
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                step(1, "Tap Instagram", "On your Home Screen, as always.")
                step(2, "Unreel opens instead", "It takes about a second. A Shortcuts automation does it.")
                step(3, "Instagram without the endless scroll", "You scroll your Feed and chat with friends inside Unreel.")
            }
            // How Unreel keeps you from slipping back: a section like the Unreel tab's, with Unreel's mark.
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                HStack(spacing: Theme.Space.xs) {
                    ShieldMark(height: markHeight)
                    SectionLabel("So you don't slip back")
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, Theme.Space.xs)
                FeatureList(items: [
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
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Calls, Live, Repost and music on posts aren't on Instagram's website, so Unreel doesn't have them either.")
                Text("Unreel is not affiliated with Instagram or Meta.")
            }
            .font(.footnote)
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.Space.xs)
        }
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

// The Unreel tab's "How Unreel works": the demo and how it works, as in onboarding.
struct HowUnreelWorksView: View {
    private static let screens: [IntroScreen] = [.demo, .howItWorks]

    @Environment(\.dismiss) private var dismiss
    @State private var screen = IntroScreen.demo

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

#if DEBUG
extension HowUnreelWorksView {
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the pager opens on the given page instead of the first.
    init(screen: IntroScreen) {
        _screen = State(initialValue: screen)
    }
}
#endif
