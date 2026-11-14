import SwiftUI
import UIKit

// The styles the screens not yet in the design system still use (the PIN screen, the redirect test, the
// tab bar); D4 moves them to Theme (Unreel/DesignSystem), which now holds Unreel's colors. Onboarding
// moved in D4.1 (its gradient, icon tiles and cards went with it). Never Instagram's gradient or glyph
// (copilot-instructions §6).
extension Color {
    // The accent as a symbol or text: Theme.mark (#5B3FF5, lighter #8E7BFF in dark mode), same values as
    // before.
    static let unreelAccent = Theme.mark
}

extension LinearGradient {
    // The app icon's (Design/app-icon.svg): #3B2FD9 → #7C3AED → #C026D3, only behind Unreel's mark
    // (UnreelIcon).
    static let unreelIcon = LinearGradient(
        colors: [Color(red: 0x3B / 255, green: 0x2F / 255, blue: 0xD9 / 255), Color(red: 0x7C / 255, green: 0x3A / 255, blue: 0xED / 255),
                 Color(red: 0xC0 / 255, green: 0x26 / 255, blue: 0xD3 / 255)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
