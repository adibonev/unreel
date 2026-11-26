import SwiftUI

// D4.4 (owner, 2026-11-15): the end of onboarding, once the trial has started or a plan is bought or found.
// What the user set, read-only, in the Unreel tab's row style and from the real settings (the PIN only as
// set or not); under it that the feed order can change any time, and their own answer to the time
// question if they gave one. Nothing is worked out beyond
// D4.2's number and nothing is promised. When it appears the shield's milestone glow comes and goes once,
// with one success haptic; with Reduce Motion the glow just stays.
struct SetupSummary: View {
    let homeFeed: BrowserStore.HomeFeed
    let isCompact: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var markHeight: CGFloat = Theme.Size.pageIcon
    @ScaledMetric(relativeTo: .largeTitle) private var compactMarkHeight: CGFloat = Theme.Size.compactPageIcon
    @State private var isGlowing = false
    @State private var hasAppeared = false

    private var protection: Protection { .shared }

    var body: some View {
        VStack(spacing: isCompact ? Theme.Space.m : Theme.Space.l) {
            VStack(spacing: isCompact ? Theme.Space.xs : Theme.Space.m) {
                ShieldMark(height: isCompact ? compactMarkHeight : markHeight, glows: isGlowing)
                Text("Here's what you chose")
                    .font(Theme.title)
                    .foregroundStyle(Theme.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                settings
                // Quiet lines under the card (owner, 2026-11-15: in the row, the note took three lines).
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text("You can change it any time in the Unreel tab.")
                    if let answer {
                        answer
                    }
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.success, trigger: hasAppeared)
        .task {
            await reward()
        }
    }

    private var settings: some View {
        VStack(spacing: 0) {
            row("play.rectangle.on.rectangle", Text("Short videos"), value: Text("Always hidden"))
            RowDivider()
            row(homeFeed == .friendsFirst ? "person.2.fill" : "clock.fill", Text("Home feed"),
                value: homeFeed == .friendsFirst ? Text("Friends first") : Text("Newest first"))
            RowDivider()
            row("circle.dashed.inset.filled", Text("Stories"), value: onOff(.stories))
            RowDivider()
            row("paperplane.fill", Text("Videos sent in DMs"), value: onOff(.reelsInDMs))
            RowDivider()
            row("lock.fill", Text("PIN"), value: PINLock.shared.isSet ? Text("Set, held by someone else") : Text("No PIN"))
            RowDivider()
            protectionRow
        }
        .themeCard()
    }

    // Protection as the Unreel tab's pill says it, with the streak's day while it's on (the day it turns on
    // is day 1).
    @ViewBuilder
    private var protectionRow: some View {
        switch protection.status {
        case .on:
            row("checkmark.shield.fill", Text("Protection is on"), value: Text("Day \(max(1, protection.streakDays))"))
        case .off, .noEntitlement:
            row("shield.slash", Text("Protection is off"))
        case .stopped:
            row("shield.slash", Text("Protection is stopped"))
        case .checking, .notSetUp:
            row("shield", Text("Protection isn't set up"))
        }
    }

    private func onOff(_ toggle: PINToggle) -> Text {
        PINToggles.shared.on.contains(toggle) ? Text("On") : Text("Off")
    }

    // A read-only row: the setting with its value at the end, or under it at accessibility text sizes.
    private func row(_ symbol: String, _ title: Text, value: Text? = nil) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return ThemeRow(symbol: symbol, title: title, description: isLarge ? value : nil) {
            if !isLarge, let value {
                value
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // The time question's answer in their words, if they gave one (not "Not sure").
    private var answer: Text? {
        guard let time = Onboarding.shared.dailyTime, let hours = time.hours else { return nil }
        switch time {
        case .halfHour:
            return Text("You told us about 30 minutes a day.")
        case .fourHoursOrMore:
            return Text("You told us \(Int(hours)) hours or more a day.")
        default:
            return Text("You told us about \(Int(hours)) hours a day.")
        }
    }

    private func reward() async {
        hasAppeared = true
        guard !reduceMotion else {
            isGlowing = true
            return
        }
        withAnimation(.easeOut(duration: 0.5)) {
            isGlowing = true
        }
        try? await Task.sleep(for: .seconds(1.6))
        withAnimation(.easeIn(duration: 0.8)) {
            isGlowing = false
        }
    }
}
