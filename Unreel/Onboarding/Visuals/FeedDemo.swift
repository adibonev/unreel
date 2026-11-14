import SwiftUI

// D4 flow (owner, 2026-11-14): the before/after demo, onboarding's step after the number and the first page
// of "How Unreel works" in the Unreel tab. A segmented control, "Instagram" / "With Unreel", starting on
// Instagram, over our feed mock (PhoneFeedMock): With Unreel collapses the Reels and the suggested post and
// puts Unreel's shield where the Reels tab was. Under it two factual lines (what's hidden, what stays) and
// the note on what Instagram's website doesn't have. A light tap on each switch, and VoiceOver hears what
// changed. The mock is a picture, so its text doesn't grow; the lines do.
struct FeedDemo: View {
    // The height the page gives the demo, so the phone fits on short screens (the iPhone SE).
    let availableHeight: CGFloat
    @State private var isFiltered: Bool
    @State private var headerHeight: CGFloat = 0
    @State private var linesHeight: CGFloat = 0

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the demo opens on "With Unreel" instead of "Instagram".
    static var startsFilteredForSnapshots = false
    #endif

    init(availableHeight: CGFloat) {
        self.availableHeight = availableHeight
        #if DEBUG
        _isFiltered = State(initialValue: Self.startsFilteredForSnapshots)
        #else
        _isFiltered = State(initialValue: false)
        #endif
    }

    // Like the welcome's phone: it shrinks so the title, the control and the two lines fit with it (the
    // note under them may need a scroll), never below half its size; at the largest text sizes the page
    // scrolls instead. Full size until measured.
    private var phoneScale: CGFloat {
        guard availableHeight > 0, headerHeight > 0, linesHeight > 0 else { return 1 }
        let room = availableHeight - headerHeight - linesHeight - Theme.Space.l * 2
        return min(1, max(0.5, room / PhoneFeedMock.size.height))
    }

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            VStack(spacing: Theme.Space.m) {
                Text("What changes in your Feed")
                    .font(Theme.title)
                    .foregroundStyle(Theme.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Picker("Feed", selection: $isFiltered) {
                    Text(verbatim: "Instagram")
                        .tag(false)
                    Text("With Unreel")
                        .tag(true)
                }
                .pickerStyle(.segmented)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            PhoneFeedMock(mode: .demo(isFiltered: isFiltered))
                .scaleEffect(phoneScale)
                .frame(width: PhoneFeedMock.size.width * phoneScale, height: PhoneFeedMock.size.height * phoneScale)
                // The lines under it say the same to VoiceOver.
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                line("eye.slash", "Reels, Explore and suggested posts are hidden.", tint: Theme.secondary)
                line("checkmark.circle.fill", "Your friends' posts, Stories and messages stay.", tint: Theme.mark)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { linesHeight = $0 }
            Text("Calls, Live, Repost and music on posts aren't on Instagram's website, so Unreel doesn't have them either.")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: isFiltered)
        .onChange(of: isFiltered) { _, filtered in
            let change = filtered
                ? String(localized: "Reels, Explore and suggested posts are hidden.")
                : String(localized: "Reels and suggested posts shown",
                         comment: "Onboarding demo: VoiceOver announcement after switching back to \"Instagram\" (the feed with Reels and suggested posts).")
            AccessibilityNotification.Announcement(change).post()
        }
    }

    private func line(_ symbol: String, _ text: LocalizedStringKey, tint: Color) -> some View {
        Label {
            Text(text)
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(tint)
        }
        .font(.subheadline)
    }
}
