import SwiftUI

// Unreel's app icon drawn in SwiftUI, for the tiles that stand for the app (onboarding's pictures, the
// Shortcuts mock, the paywall): the white mark on the icon's purple-to-magenta gradient with its soft
// glow and shadow, in the icon's proportions (Design/app-icon.svg).
struct UnreelIcon: View {
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(LinearGradient.unreelIcon)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(RadialGradient(colors: [.white.opacity(0.2), .white.opacity(0)], center: UnitPoint(x: 0.3, y: 0.2),
                                         startRadius: 0, endRadius: size * 0.9))
            }
            .overlay {
                UnreelMarkShape()
                    .fill(.white)
                    .frame(width: size * 620 / 1024, height: size * 730 / 1024)
                    // On the icon the mark sits a little below the middle (y 164–894 of 1024).
                    .offset(y: size * 17 / 1024)
                    .shadow(color: Color(red: 0x14 / 255, green: 0x09 / 255, blue: 0x3F / 255).opacity(0.35),
                            radius: size * 0.02, y: size * 0.014)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
