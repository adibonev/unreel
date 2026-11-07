import SwiftUI

// Phase 6b, reworked 2026-11-07 (owner): what the customer gets, before setup starts (four swipeable
// screens: the story, what Unreel hides, what you keep, how it works), and again from the Unreel tab
// ("How Unreel works": the last three). Same look as the Unreel tab.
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch screen {
                case .story: story
                case .hidden: hidden
                case .kept: kept
                case .howItWorks: howItWorks
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 32)
            .entranceEffect()
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
    }

    // Why Unreel exists, over the feed mock where a Reel gets removed.
    private var story: some View {
        VStack(spacing: 28) {
            PhoneFeedMock()
            VStack(spacing: 12) {
                Text("Lost hours to Reels again?")
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text("You open Instagram to see your friends, and twenty minutes later you're watching strangers' videos. Reels are made to keep you there. We made Unreel so you get your friends and your messages without them.")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var hidden: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("What Unreel hides")
            FeatureList(mark: .hidden, items: [
                .init(symbol: "play.rectangle.fill", color: .red, title: "Reels",
                      detail: "The Reels tab and the Reels in your feed, on profiles and in search."),
                .init(symbol: "square.grid.3x3.fill", color: .orange, title: "Explore",
                      detail: "The grid that keeps loading videos from accounts you don't know."),
                .init(symbol: "person.crop.circle.badge.plus", color: .pink, title: "Suggested posts",
                      detail: "Posts from accounts you don't follow."),
                .init(symbol: "bubble.left.fill", color: .purple, title: "Reels in messages",
                      detail: "Reels friends send you stay closed until you allow them in the Unreel tab."),
            ])
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .unreelCard()
        }
    }

    private var kept: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("What you keep")
            FeatureList(mark: .kept, items: [
                .init(symbol: "house.fill", color: .unreelAccent, title: "Your feed",
                      detail: "People you follow, friends first or newest first."),
                .init(symbol: "circle.dashed", color: .pink, title: "Stories",
                      detail: "Your friends' stories and your own."),
                .init(symbol: "paperplane.fill", color: .blue, title: "Messages",
                      detail: "Your chats, with the unread badge."),
                .init(symbol: "plus.app.fill", color: .teal, title: "Posting",
                      detail: "Share photos and stories."),
                .init(symbol: "magnifyingglass", color: .gray, title: "Search and profiles",
                      detail: "Look people up and open their profiles."),
                .init(symbol: "bell.fill", color: .orange, title: "Notifications",
                      detail: "Instagram keeps sending them."),
            ])
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .unreelCard()
            Text("Calls, Live, Repost and music on posts aren't on Instagram's website, so Unreel doesn't have them either.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("How it works")
            AppHopVisual()
            VStack(alignment: .leading, spacing: 14) {
                step(1, "Tap Instagram", "On your Home Screen, as always.")
                step(2, "Unreel opens instead", "It takes about a second. A Shortcuts automation does it.")
                step(3, "Instagram without the Reels", "You scroll your feed and chat with friends inside Unreel.")
            }
            // How Unreel keeps you from slipping back, in a card tinted with its accent.
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    UnreelMarkShape()
                        .fill(LinearGradient.unreelIcon)
                        .frame(width: 18 * UnreelMarkShape.aspectRatio, height: 18)
                        .accessibilityHidden(true)
                    Text("So you don't slip back")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 12)
                FeatureList(mark: .none, items: [
                    .init(symbol: "lock.fill", color: .unreelAccent, title: "The Instagram app locks",
                          detail: "After a minute of use, Screen Time locks it until the automation is back."),
                    .init(symbol: "safari.fill", color: .blue, title: "instagram.com is blocked",
                          detail: "Safari and other browsers can't open it while you're out of Unreel."),
                    .init(symbol: "clock.fill", color: .orange, title: "Changes wait 48 hours",
                          detail: "This covers turning anything back on and stopping protection."),
                    .init(symbol: "key.fill", color: .indigo, title: "A PIN skips the wait",
                          detail: "It's optional. Someone you trust keeps it."),
                ])
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.unreelAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.unreelAccent.opacity(0.25), lineWidth: 1)
            }
            Text("Unreel is not affiliated with Instagram or Meta.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func step(_ number: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number.formatted())
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(LinearGradient.unreel, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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
            VStack(spacing: 10) {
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
                PageDots(count: Self.screens.count, current: Self.screens.firstIndex(of: screen) ?? 0)
                    .padding(.bottom, 8)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(.unreelAccent)
    }
}
