import SwiftUI

// D4.2, the personal number (CLAUDE.md, owner 2026-11-10): the days a year in Instagram, worked out from
// the onboarding answer only. Nothing else: no lifetime, no "lost", no comparison with others, no promise.
// In the streak's big-number style; it counts up once (0.8 s, easing out) with a light tap at the end, and
// with Reduce Motion it's just there. VoiceOver reads the sentence, which has the number, not the count.
struct YearNumber: View {
    let days: Int
    // For "4 hours or more": the days are a floor.
    let isAtLeast: Bool
    @State private var shown = 0.0
    @State private var isCounted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = Theme.streakSize

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            CountingNumber(value: shown)
                .font(Theme.streak(size: numberSize))
                .monospacedDigit()
                .foregroundStyle(Theme.primary)
                .accessibilityHidden(true)
            Group {
                if isAtLeast {
                    Text("That's at least \(days) days a year on Instagram.")
                } else {
                    Text("That's about \(days) days a year on Instagram.")
                }
            }
            .font(Theme.title)
            .foregroundStyle(Theme.primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            Text("Unreel keeps your friends and your messages and hides the short videos.")
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: isCounted) { _, counted in counted }
        .onAppear {
            guard !isCounted else { return }
            if reduceMotion {
                shown = Double(days)
                isCounted = true
            } else {
                withAnimation(.easeOut(duration: 0.8)) {
                    shown = Double(days)
                } completion: {
                    isCounted = true
                }
            }
        }
    }
}

// A whole number that SwiftUI can animate from one value to another, frame by frame.
private struct CountingNumber: View, Animatable {
    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Int(value.rounded()), format: .number)
    }
}
