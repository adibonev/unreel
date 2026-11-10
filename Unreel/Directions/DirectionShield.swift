#if DEBUG
import SwiftUI

// D2: Unreel's mark in a direction's style: solid in the accent (A, B), today's gradient only inside it
// (A2), or light with a soft accent glow behind it (C). `glows` adds that glow to any style (B2's
// milestone moment) behind the shield without taking room, so the screen doesn't move on the day it
// shows (run 42903295878: the hero grew ~30 pt on 7 and 100 days). Static: nothing pulses.
struct DirectionShield: View {
    let theme: DirectionTheme
    let height: CGFloat
    var glows = false

    var body: some View {
        ZStack {
            if theme.shield == .glow {
                glow()
            }
            switch theme.shield {
            case .accent:
                UnreelMarkShape(isFilled: true)
                    .fill(theme.mark)
                    .frame(width: height * UnreelMarkShape.aspectRatio, height: height)
            case .gradient:
                UnreelMarkShape(isFilled: true)
                    .fill(LinearGradient.unreel)
                    .frame(width: height * UnreelMarkShape.aspectRatio, height: height)
            case .glow:
                UnreelMarkShape(isFilled: true)
                    .fill(theme.primary)
                    .frame(width: height * UnreelMarkShape.aspectRatio, height: height)
            }
        }
        .background {
            if glows, theme.shield != .glow {
                glow()
            }
        }
        .accessibilityHidden(true)
    }

    private func glow() -> some View {
        Circle()
            .fill(theme.accent.opacity(0.45))
            .frame(width: height * 1.8, height: height * 1.8)
            .blur(radius: height * 0.5)
    }
}
#endif
