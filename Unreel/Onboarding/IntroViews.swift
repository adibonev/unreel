import SwiftUI

// Phase 6b: what the customer gets, before setup starts (three swipeable screens), and again from the
// Unreel tab ("How Unreel works": What changes, How it works). Same look as the Unreel tab.
enum IntroScreen: Int, CaseIterable, Identifiable {
    case welcome
    case whatChanges
    case howItWorks

    var id: Self { self }
}

// One intro screen: a picture first, then a short title and line (show, don't tell). A plain scroll
// view that flashes its indicator, so a long page (How it works, large text) is seen to go on (build
// 85: its last footnote looked cut).
struct IntroPage: View {
    let screen: IntroScreen

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch screen {
                case .welcome: welcome
                case .whatChanges: whatChanges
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

    private var welcome: some View {
        VStack(spacing: 28) {
            PhoneFeedMock()
            VStack(spacing: 10) {
                Text("Instagram, without Reels.")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                Text("Your friends' posts, stories and messages, inside Unreel. Reels are gone for good.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var whatChanges: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("What changes")
            groupLabel("Hidden", color: .red)
            LazyVGrid(columns: columns, spacing: 12) {
                FeatureTile(symbol: "play.rectangle.fill", color: .red, title: "Reels", detail: "Feed, profiles and search", isKept: false)
                FeatureTile(symbol: "square.grid.3x3.fill", color: .orange, title: "Explore", detail: "Random posts and reels", isKept: false)
                FeatureTile(symbol: "person.crop.circle.badge.plus", color: .pink, title: "Suggested posts", detail: "From accounts you don't follow", isKept: false)
            }
            groupLabel("Kept", color: .green)
            LazyVGrid(columns: columns, spacing: 12) {
                FeatureTile(symbol: "person.2.fill", color: .unreelAccent, title: "Friends", detail: "Their posts and stories", isKept: true)
                FeatureTile(symbol: "paperplane.fill", color: .blue, title: "Messages", detail: "With their notifications", isKept: true)
                FeatureTile(symbol: "plus.app.fill", color: .teal, title: "Posting", detail: "Photos and stories", isKept: true)
                FeatureTile(symbol: "magnifyingglass", color: .gray, title: "Search", detail: "People, tags and profiles", isKept: true)
            }
            Text("Someone sends you a reel? You can allow just that one later.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("How it works")
            AppHopVisual()
            VStack(alignment: .leading, spacing: 14) {
                step(1, "Tap Instagram", "On your Home Screen, as always.")
                step(2, "Unreel opens instead", "A Shortcuts automation does it. Notifications keep coming.")
                step(3, "Instagram without the Reels", "Your feed, stories and messages, inside Unreel.")
            }
            VStack(alignment: .leading, spacing: 12) {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Strict on purpose")
                            .font(.headline)
                        Text("Turning something off is instant. Turning it back on, or stopping protection, needs a PIN held by someone you trust, or 48 hours.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    IconTile(symbol: "lock.fill", color: .unreelAccent)
                }
                Label {
                    Text("Remove the automation and Screen Time locks the real Instagram until it's back.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } icon: {
                    IconTile(symbol: "hourglass", color: .indigo)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .unreelCard()
            VStack(alignment: .leading, spacing: 6) {
                Text("Not available on Instagram's website, so not in Unreel: calls, Live, Repost, music on posts.")
                Text("Unreel is not affiliated with Instagram or Meta.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func groupLabel(_ text: LocalizedStringKey, color: Color) -> some View {
        Text(text)
            .font(.subheadline.bold())
            .textCase(.uppercase)
            .foregroundStyle(color)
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

// The Unreel tab's "How Unreel works": What changes and How it works again.
struct HowUnreelWorksView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var screen = IntroScreen.whatChanges

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                // The width it's offered (see OnboardingView's welcome).
                GeometryReader { proxy in
                    TabView(selection: $screen) {
                        IntroPage(screen: .whatChanges)
                            .tag(IntroScreen.whatChanges)
                        IntroPage(screen: .howItWorks)
                            .tag(IntroScreen.howItWorks)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
                PageDots(count: 2, current: screen == .whatChanges ? 0 : 1)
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
