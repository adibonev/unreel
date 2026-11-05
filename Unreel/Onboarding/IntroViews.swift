import SwiftUI

// Phase 6b: what the customer gets, before setup starts (three swipeable screens), and again from the
// Unreel tab ("How Unreel works": What changes, How it works). Same look as the Unreel tab.
enum IntroScreen: Int, CaseIterable, Identifiable {
    case welcome
    case whatChanges
    case howItWorks

    var id: Self { self }
}

struct IntroPage: View {
    let screen: IntroScreen

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch screen {
                case .welcome: welcome
                case .whatChanges: whatChanges
                case .howItWorks: howItWorks
                }
            }
            // Fills the page, so long titles wrap instead of widening it.
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
    }

    private var welcome: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 104, height: 104)
                .background(LinearGradient.unreel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: Color.unreelAccent.opacity(0.35), radius: 18, y: 8)
                .accessibilityHidden(true)
                .padding(.top, 32)
            Text("Instagram, without Reels.")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text("Your friends' posts, stories and messages, inside Unreel. Reels are gone for good.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var whatChanges: some View {
        VStack(alignment: .leading, spacing: 20) {
            title("What changes")
            group("Hidden", symbol: "eye.slash.fill", color: .red, items: [
                "Reels everywhere (feed, profiles, search)",
                "Explore",
                "Suggested posts from accounts you don't follow",
            ])
            group("Kept", symbol: "checkmark", color: .green, items: [
                "Posts and stories from people you follow",
                "Messages and their notifications",
                "Posting photos and stories",
                "Search and profiles",
            ])
            Text("Someone sends you a reel? You can allow just that one later.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 20) {
            title("How it works")
            VStack(alignment: .leading, spacing: 16) {
                step(1, "You tap Instagram → Unreel opens instead. A Shortcuts automation does this; you'll set it up in a minute, and your notifications keep coming.")
                step(2, "Instagram runs inside Unreel, with Reels removed.")
                step(3, "Remove the automation and Screen Time locks the real Instagram until it's back.")
            }
            .padding(16)
            .unreelCard()
            Label("Strict on purpose: turning something off is instant; turning it back on or stopping protection needs a PIN held by someone you trust, or 48 hours.",
                  systemImage: "lock.fill")
                .font(.subheadline)
            Text("Not available on Instagram's website, so not in Unreel: calls, Live, Repost, music on posts.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)
    }

    private func group(_ title: LocalizedStringKey, symbol: String, color: Color, items: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: symbol)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(color)
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    Text(items[index])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .unreelCard()
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number.formatted())
                .font(.headline.monospacedDigit())
                .foregroundStyle(Color.unreelAccent)
                .frame(minWidth: 18)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// The Unreel tab's "How Unreel works": What changes and How it works again.
struct HowUnreelWorksView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            // The width it's offered (see OnboardingView's welcome).
            GeometryReader { proxy in
                TabView {
                    IntroPage(screen: .whatChanges)
                    IntroPage(screen: .howItWorks)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .frame(width: proxy.size.width, height: proxy.size.height)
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
