import SwiftUI

// Which milestone's moment is showing (ContentView's sheet).
struct MilestoneMoment: Identifiable {
    let days: Int

    var id: Int { days }
}

// D5 (owner, 2026-11-15): a streak milestone's moment, once per milestone, on the first open it's due
// (Milestones, ContentView). The shield with its glow coming in once, the day count in the streak's style,
// a title and one plain line, one success haptic, and one button to close. No sharing, no numbers but the
// days, no claims. With Reduce Motion the glow is just there. The sheet is as tall as its content, and
// grows at large text sizes.
struct MilestoneSheet: View {
    let days: Int
    // The moment is on screen (Milestones.markShown).
    var appeared: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var markHeight: CGFloat = Theme.Size.pageIcon
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = Theme.streakSize
    @State private var isGlowing = false
    @State private var hasAppeared = false
    @State private var height: CGFloat = 0

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            ShieldMark(height: markHeight, glows: isGlowing)
            VStack(spacing: Theme.Space.s) {
                Text(days, format: .number)
                    .font(Theme.streak(size: numberSize))
                    .monospacedDigit()
                    .foregroundStyle(Theme.primary)
                title
                    .font(Theme.title)
                    .foregroundStyle(Theme.primary)
                    .accessibilityAddTraits(.isHeader)
                line
                    .foregroundStyle(Theme.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            Button("Done") {
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, Theme.Space.xxl)
        .padding(.bottom, Theme.Space.xs)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents(height > 0 ? [.height(height)] : [.medium])
        .presentationBackground(Theme.background)
        .sensoryFeedback(.success, trigger: hasAppeared)
        .task {
            appeared()
            hasAppeared = true
            if reduceMotion {
                isGlowing = true
            } else {
                withAnimation(.easeOut(duration: 0.8)) {
                    isGlowing = true
                }
            }
        }
    }

    private var title: Text {
        switch days {
        case 7: Text("Your first week")
        case 30: Text("A whole month")
        default: Text("A hundred days")
        }
    }

    private var line: Text {
        switch days {
        case 7: Text("You've kept protection on every day for a week.")
        case 30: Text("You've kept protection on every day for a month.")
        default: Text("You've kept protection on every day for a hundred days.")
        }
    }
}
