#if DEBUG
import SwiftUI

// D2: the Unreel tab's hero in a direction's style: the shield, the status, the streak (monospaced
// digits; SF Mono bold in B) and what it counts. A card in A, A2 and B; C sits on its base, the shield
// glowing.
struct DirectionHero: View {
    let theme: DirectionTheme
    let streakDays: Int
    @ScaledMetric(relativeTo: .largeTitle) private var streakSize: CGFloat = 64
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 48

    var body: some View {
        VStack(spacing: theme.space * 2) {
            DirectionShield(theme: theme, height: shieldHeight)
                .padding(.top, theme.space)
            HStack(spacing: theme.space) {
                Circle()
                    .fill(theme.mark)
                    .frame(width: theme.space, height: theme.space)
                    .accessibilityHidden(true)
                Text("Protection is on")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.primary)
            }
            .padding(.horizontal, theme.space * 2)
            .padding(.vertical, theme.space)
            .background(theme.shield == .glow ? theme.card : theme.background, in: Capsule())
            VStack(spacing: theme.space / 2) {
                Text(streakDays, format: .number)
                    .font(theme.streak(size: streakSize))
                    .monospacedDigit()
                    .foregroundStyle(theme.primary)
                Text("Days protected")
                    .font(theme.isMono ? theme.label : .body.weight(.semibold))
                    .tracking(theme.isMono ? theme.labelTracking : 0)
                    .textCase(theme.isMono ? .uppercase : nil)
                    .foregroundStyle(theme.isMono ? theme.secondary : theme.primary)
            }
            Text("Days in a row with protection on.")
                .font(.footnote)
                .foregroundStyle(theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(theme.space * 3)
        .background {
            if theme.shield != .glow {
                RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                    .fill(theme.card)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
#endif
