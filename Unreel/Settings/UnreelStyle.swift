import SwiftUI
import UIKit

// The styles the screens not yet in the design system still use (onboarding, the PIN screen, the redirect
// test, the tab bar); D4 moves them to Theme (Unreel/DesignSystem), which now holds Unreel's colors.
// Never Instagram's gradient or glyph (copilot-instructions §6).
extension Color {
    // The accent as a symbol or text: Theme.mark (#5B3FF5, lighter #8E7BFF in dark mode), same values as
    // before.
    static let unreelAccent = Theme.mark
}

extension LinearGradient {
    // Indigo #4338CA → violet #8B5CF6. Gone from the UI (owner, 2026-11-10: it stays only in the app icon);
    // left only for onboarding's three uses until D4.
    static let unreel = LinearGradient(
        colors: [Color(red: 0x43 / 255, green: 0x38 / 255, blue: 0xCA / 255), Color(red: 0x8B / 255, green: 0x5C / 255, blue: 0xF6 / 255)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // The app icon's (Design/app-icon.svg): #3B2FD9 → #7C3AED → #C026D3, only behind Unreel's mark
    // (UnreelIcon).
    static let unreelIcon = LinearGradient(
        colors: [Color(red: 0x3B / 255, green: 0x2F / 255, blue: 0xD9 / 255), Color(red: 0x7C / 255, green: 0x3A / 255, blue: 0xED / 255),
                 Color(red: 0xC0 / 255, green: 0x26 / 255, blue: 0xD3 / 255)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// A Settings-style icon: an SF Symbol in a tinted rounded square, sized with Dynamic Type (onboarding until D4).
struct IconTile: View {
    let symbol: String
    let color: Color
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 30

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension View {
    // A rounded card on the grouped background (onboarding until D4; the design system's is themeCard()).
    func unreelCard() -> some View {
        background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
