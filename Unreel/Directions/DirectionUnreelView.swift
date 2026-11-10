#if DEBUG
import SwiftUI

// D2: the Unreel tab with protection on and a 7-day streak, in one direction's style. The same content
// and String Catalog keys as UnreelView in that state (no PIN, Friends first, Stories on, Reels sent in
// DMs off, setup all working, Post in Instagram with 2 left), drawn static, only to compare directions.
struct DirectionUnreelView: View {
    let theme: DirectionTheme
    var streakDays = 7
    @State private var stories = true
    @State private var reelsInDMs = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 24

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.space * 3) {
                Text(verbatim: "Unreel")
                    .font(theme.title)
                    .foregroundStyle(theme.primary)
                    .padding(.horizontal, theme.space)
                DirectionHero(theme: theme, streakDays: streakDays)
                postCard()
                DirectionSection(theme: theme, title: "Home feed", footer: "Reels and suggested posts stay hidden either way.") {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: theme.space))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: theme.space))
                    layout {
                        feedCard(symbol: "person.2.fill", "Friends first",
                                 "Instagram's own order, with friends' posts and stories first. You'll still see ads.", isSelected: true)
                        feedCard(symbol: "clock.fill", "Newest first", "Accounts you follow, newest first, with no ads.", isSelected: false)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                DirectionSection(theme: theme, title: "Allowed",
                                 footer: "Turning something off works right away. Turning it back on needs the PIN, or takes 48 hours without it.") {
                    VStack(spacing: 0) {
                        toggleRow(symbol: "circle.dashed.inset.filled", "Stories", "When it's off, Unreel hides stories and highlights.", isOn: $stories)
                        divider()
                        toggleRow(symbol: "paperplane.fill", "Reels sent in DMs", "A reel someone sends you plays on its own, without the next ones.",
                                  isOn: $reelsInDMs)
                    }
                    .directionCard(theme)
                }
                DirectionSection(theme: theme, title: "PIN", footer: "It's optional. Someone you trust picks the PIN and keeps it.") {
                    VStack(spacing: theme.space * 2) {
                        HStack(spacing: theme.space * 2) {
                            icon("lock.fill")
                            Text("No PIN")
                                .foregroundStyle(theme.primary)
                            Spacer(minLength: 0)
                        }
                        Text("Set PIN")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(theme.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, theme.space * 2)
                            .background(theme.separator, in: RoundedRectangle(cornerRadius: theme.controlRadius, style: .continuous))
                    }
                    .padding(theme.space * 2)
                    .directionCard(theme)
                }
                navigationRow(symbol: "questionmark.circle", "How Unreel works")
                DirectionSection(theme: theme, title: "Setup", footer: "Unreel uses Screen Time only to notice when the real Instagram is used.") {
                    VStack(spacing: 0) {
                        setupRow(symbol: "hourglass", "Screen Time", okLabel: "Screen Time access is allowed.")
                        divider()
                        setupRow(symbol: nil, "Instagram app", okLabel: "The Instagram app is selected.")
                        divider()
                        setupRow(symbol: "arrow.uturn.backward", "Automation", okLabel: "The automation brings you back from Instagram.")
                        divider()
                        setupRow(symbol: "lock.fill", "Screen Time lock", okLabel: "Screen Time locks the real Instagram after a minute.")
                    }
                    .directionCard(theme)
                }
                // Quiet on purpose, as in the app; one accent, so no red here.
                VStack(spacing: theme.space) {
                    Text("Stop protection")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(theme.primary)
                    Text("With the PIN, protection stops at once. Without it, it stops 48 hours later.")
                        .font(.footnote)
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, theme.space * 2)
            .padding(.top, theme.space)
            // Room for the floating tab bar.
            .padding(.bottom, theme.space * 12)
        }
        .background(theme.background.ignoresSafeArea())
        .tint(theme.accent)
    }

    // Every SF Symbol in the direction's one symbol color.
    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.body)
            .foregroundStyle(theme.secondary)
            .frame(width: iconWidth)
            .accessibilityHidden(true)
    }

    // A hairline between rows inside a card (no outlines around cards).
    private func divider() -> some View {
        Rectangle()
            .fill(theme.separator)
            .frame(height: 1 / displayScale)
            .padding(.leading, theme.space * 4 + iconWidth)
    }

    // As in the real card: the count under the description, the icon above the text at accessibility sizes.
    private func postCard() -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: theme.space))
            : AnyLayout(HStackLayout(spacing: theme.space * 2))
        return HStack(spacing: theme.space * 2) {
            layout {
                icon("plus.app.fill")
                VStack(alignment: .leading, spacing: theme.space / 2) {
                    Text("Post in Instagram")
                        .foregroundStyle(theme.primary)
                    Text("Use the real app for music or Close Friends.")
                        .font(.footnote)
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(PostWindow.perDay) left today")
                        .font(.footnote)
                        .foregroundStyle(theme.secondary)
                }
            }
            Spacer(minLength: theme.space)
            chevron()
        }
        .padding(theme.space * 2)
        .directionCard(theme)
    }

    private func feedCard(symbol: String, _ title: LocalizedStringKey, _ description: LocalizedStringKey, isSelected: Bool) -> some View {
        VStack(spacing: theme.space) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(theme.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.primary)
            Text(description)
                .font(.footnote)
                .foregroundStyle(theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? theme.mark : theme.secondary)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(theme.space * 2)
        .directionCard(theme)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // At accessibility sizes the row drops its icon: the text and the switch need the width (run
    // 42892287362: the description was squeezed into a narrow column).
    private func toggleRow(symbol: String, _ title: LocalizedStringKey, _ description: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        HStack(spacing: theme.space * 2) {
            if !dynamicTypeSize.isAccessibilitySize {
                icon(symbol)
            }
            Toggle(isOn: isOn) {
                VStack(alignment: .leading, spacing: theme.space / 2) {
                    Text(title)
                        .foregroundStyle(theme.primary)
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.accent)
        }
        .padding(theme.space * 2)
    }

    private func navigationRow(symbol: String, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: theme.space * 2) {
            icon(symbol)
            Text(title)
                .foregroundStyle(theme.primary)
            Spacer(minLength: theme.space)
            chevron()
        }
        .padding(theme.space * 2)
        .directionCard(theme)
    }

    // A nil symbol is the Instagram row: the direction's one-color stand-in (B2), or Instagram's own icon
    // (Meta's glyph on its white tile) as in the app.
    private func setupRow(symbol: String?, _ title: LocalizedStringKey, okLabel: LocalizedStringKey) -> some View {
        HStack(spacing: theme.space * 2) {
            if let symbol = symbol ?? theme.instagramSymbol {
                icon(symbol)
            } else {
                InstagramAppIcon(size: iconWidth)
            }
            Text(title)
                .foregroundStyle(theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: theme.space)
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(theme.mark)
                .accessibilityLabel(Text(okLabel))
        }
        .padding(theme.space * 2)
    }

    private func chevron() -> some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(theme.secondary)
            .accessibilityHidden(true)
    }
}
#endif
