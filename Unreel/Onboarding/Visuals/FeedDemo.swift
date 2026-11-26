import SwiftUI

// D4 flow (owner, 2026-11-14): the before/after demo, onboarding's step after the number and the first page
// of "How Unreel works" in the Unreel tab. A segmented control, "Instagram" / "With Unreel", starting on
// Instagram, over our feed mock (PhoneFeedMock): With Unreel collapses the Reels and the suggested post and
// puts Unreel's shield where the Reels tab was. Under it two factual lines: what's hidden and what stays
// (the note on what Instagram's website doesn't have is in How it works, owner 2026-11-15). A light tap on
// each switch, and VoiceOver hears what changed. The mock is a picture, so its text doesn't grow; the lines
// do.
struct FeedDemo: View {
    // The phone's smallest readable scale; below it the phone's screen gets shorter instead. Under half its
    // size it stops shrinking and the page scrolls.
    private static let readableScale: CGFloat = 0.65
    private static let smallestScale: CGFloat = 0.5

    // The height the page gives the demo, so the phone fits on short screens (the iPhone SE), and who to
    // tell whether it fits without scrolling (onboarding then keeps no room for the fade above Continue).
    let availableHeight: CGFloat
    let fitsChanged: (Bool) -> Void
    @State private var isFiltered: Bool
    @State private var headerHeight: CGFloat = 0
    @State private var linesHeight: CGFloat = 0

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the demo opens on "With Unreel" instead of "Instagram".
    static var startsFilteredForSnapshots = false
    #endif

    init(availableHeight: CGFloat, fitsChanged: @escaping (Bool) -> Void = { _ in }) {
        self.availableHeight = availableHeight
        self.fitsChanged = fitsChanged
        #if DEBUG
        _isFiltered = State(initialValue: Self.startsFilteredForSnapshots)
        #else
        _isFiltered = State(initialValue: false)
        #endif
    }

    // The phone fills the height the title, the switch and the two lines leave, so both lines are fully
    // visible at the default text size, on the iPhone SE too (owner, 2026-11-15). Where that would make it
    // smaller than readable, it keeps the readable scale with a shorter screen, never shorter than the
    // Reels row and the suggested post need; only then does it shrink further, never under half its size
    // (at accessibility text sizes the page scrolls instead). Full size until measured.
    private var phone: (scale: CGFloat, screenHeight: CGFloat) {
        guard availableHeight > 0, headerHeight > 0, linesHeight > 0 else {
            return (1, Theme.Size.picture)
        }
        let room = availableHeight - headerHeight - linesHeight - Theme.Space.m * 2
        let full = PhoneFeedMock.size.height
        if room >= full * Self.readableScale {
            return (min(1, room / full), Theme.Size.picture)
        }
        let shortest = PhoneFeedMock.frameSize(screenHeight: PhoneFeedMock.shortestDemoScreen).height
        if room >= shortest * Self.readableScale {
            return (Self.readableScale, PhoneFeedMock.screenHeight(frameHeight: room / Self.readableScale))
        }
        return (max(Self.smallestScale, room / shortest), PhoneFeedMock.shortestDemoScreen)
    }

    // The title, the switch, the phone (at least at half its size) and both lines fit the given height.
    // True until measured.
    private var fits: Bool {
        guard availableHeight > 0, headerHeight > 0, linesHeight > 0 else { return true }
        let room = availableHeight - headerHeight - linesHeight - Theme.Space.m * 2
        return room >= PhoneFeedMock.frameSize(screenHeight: PhoneFeedMock.shortestDemoScreen).height * Self.smallestScale
    }

    private var phoneView: some View {
        let phone = self.phone
        let size = PhoneFeedMock.frameSize(screenHeight: phone.screenHeight)
        return PhoneFeedMock(mode: .demo(isFiltered: isFiltered), screenHeight: phone.screenHeight)
            .scaleEffect(phone.scale)
            .frame(width: size.width * phone.scale, height: size.height * phone.scale)
            // The lines under it say the same to VoiceOver.
            .accessibilityHidden(true)
    }

    var body: some View {
        VStack(spacing: Theme.Space.m) {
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
            phoneView
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                line("eye.slash", "Short videos, Explore and suggested posts are hidden.", tint: Theme.secondary)
                line("checkmark.circle.fill", "Your friends' posts, Stories and messages stay.", tint: Theme.mark)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { linesHeight = $0 }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: isFiltered)
        .onChange(of: fits, initial: true) { _, fits in
            fitsChanged(fits)
        }
        .onChange(of: isFiltered) { _, filtered in
            let change = filtered
                ? String(localized: "Short videos, Explore and suggested posts are hidden.")
                : String(localized: "Short videos and suggested posts shown",
                         comment: "Onboarding demo: VoiceOver announcement after switching back to \"Instagram\" (the feed with short videos and suggested posts).")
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
