import SwiftUI

// Unreel's mark, solid in the accent. With `glows`, the milestone moment's soft accent glow behind it: it
// takes no room (the screen doesn't move on the day it shows) and it's static, so nothing pulses.
struct ShieldMark: View {
    let height: CGFloat
    var glows = false

    var body: some View {
        UnreelMarkShape(isFilled: true)
            .fill(Theme.mark)
            .frame(width: height * UnreelMarkShape.aspectRatio, height: height)
            .background {
                if glows {
                    Circle()
                        .fill(Theme.accent.opacity(Theme.Glow.opacity))
                        .frame(width: height * Theme.Glow.size, height: height * Theme.Glow.size)
                        .blur(radius: height * Theme.Glow.blur)
                }
            }
            .accessibilityHidden(true)
    }
}
