import SwiftUI
import UIKit

// Unreel's own look (owner, 2026-11-05), never Instagram's gradient or glyph (copilot-instructions
// §6). Accent: indigo-violet #5B3FF5, lighter in dark mode (#8E7BFF) for contrast. Gradient: indigo
// #4338CA → violet #8B5CF6. Used for the Unreel tab's icon, its hero card, buttons and selections.
extension Color {
    static let unreelAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x8E / 255, green: 0x7B / 255, blue: 0xFF / 255, alpha: 1)
            : UIColor(red: 0x5B / 255, green: 0x3F / 255, blue: 0xF5 / 255, alpha: 1)
    })
}

extension LinearGradient {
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

// A Settings-style icon: an SF Symbol in a tinted rounded square, sized with Dynamic Type.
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
    // A rounded card on the grouped background.
    func unreelCard() -> some View {
        background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
