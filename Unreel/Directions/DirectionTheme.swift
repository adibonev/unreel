#if DEBUG
import SwiftUI
import UIKit

// D2 (owner, 2026-11-10): one visual direction's tokens for the Unreel tab and the paywall, compared in
// DEBUG-only previews (the debug menu's design directions, ScreenSnapshotTests' d2-* pictures). One value
// per direction below, so the winner can become the app's real theme. Every direction keeps #5B3FF5 as
// its only accent; in dark mode its fills are #6A50FF (the same hue, a little lighter: toggles reach 3:1
// on the dark cards and white button text stays at 5:1) and its symbols and text #8E7BFF. SF Symbols in
// one color, the 8-point grid, four text sizes (the streak, titles, body, footnote), radius 12–16 and no
// card outlines.
struct DirectionTheme: Identifiable {
    // The shield in the hero and on the paywall.
    enum Shield {
        case accent
        // Today's gradient, kept only inside the shield (A2).
        case gradient
        // Light, with a soft accent glow behind it (C).
        case glow
    }

    // File names and the debug menu: A, A2, B, C.
    let id: String
    let name: String
    let background: Color
    let card: Color
    let separator: Color
    let primary: Color
    // Secondary text and every SF Symbol.
    let secondary: Color
    // Fills: the main button and the toggles.
    let accent: Color
    // Checks, selection marks and the trial line; C keeps purple to the glow and the main button.
    let mark: Color
    let shield: Shield
    // B: section labels in SF Mono caps with wide tracking, the streak in SF Mono bold.
    let isMono: Bool
    // B2: C's soft glow behind the shield, only as a milestone moment (DirectionHero).
    var glowsOnMilestones = false
    // B2: a soft fade above the paywall's button instead of a hard edge, so the plans visibly scroll under it.
    var fadesAboveFooter = false
    // B2: the Instagram setup row as a one-color SF Symbol like the other rows (nil: Meta's glyph on its tile).
    var instagramSymbol: String?
    // B2: on heights where the paywall's Yearly and Monthly wouldn't show above the button, a smaller
    // shield and the benefits and the 48-hour line below the plans (DirectionPaywallView).
    var compactsOnShortHeights = false

    let cardRadius: CGFloat = 16
    let controlRadius: CGFloat = 12
    // The 8-point grid.
    let space: CGFloat = 8

    var title: Font {
        .title.bold()
    }

    var label: Font {
        isMono ? .system(.footnote, design: .monospaced, weight: .semibold) : .footnote.weight(.semibold)
    }

    var labelTracking: CGFloat {
        isMono ? 1.6 : 0.4
    }

    func streak(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: isMono ? .monospaced : .default)
    }

    static let all: [DirectionTheme] = [DirectionTheme.quiet, DirectionTheme.quietGradient, DirectionTheme.warmPaper,
                                        DirectionTheme.warmPaper2, DirectionTheme.nightCalm]

    // A "Quiet": white / near-black, black text, light grey cards; the accent only on the main button,
    // the checks, the toggles and the shield.
    static let quiet = DirectionTheme(
        id: "A", name: "Quiet",
        background: DirectionTheme.color(0xFFFFFF, 0x0E0E10),
        card: DirectionTheme.color(0xF2F2F4, 0x1C1C1F),
        separator: DirectionTheme.color(0xE0E0E5, 0x2C2C31),
        primary: DirectionTheme.color(0x000000, 0xFFFFFF),
        secondary: DirectionTheme.color(0x5C5C63, 0xA0A0A8),
        accent: DirectionTheme.color(0x5B3FF5, 0x6A50FF),
        mark: DirectionTheme.color(0x5B3FF5, 0x8E7BFF),
        shield: .accent, isMono: false
    )

    // A2: A with today's gradient kept only inside the shield.
    static let quietGradient = DirectionTheme(
        id: "A2", name: "Quiet, gradient shield",
        background: DirectionTheme.color(0xFFFFFF, 0x0E0E10),
        card: DirectionTheme.color(0xF2F2F4, 0x1C1C1F),
        separator: DirectionTheme.color(0xE0E0E5, 0x2C2C31),
        primary: DirectionTheme.color(0x000000, 0xFFFFFF),
        secondary: DirectionTheme.color(0x5C5C63, 0xA0A0A8),
        accent: DirectionTheme.color(0x5B3FF5, 0x6A50FF),
        mark: DirectionTheme.color(0x5B3FF5, 0x8E7BFF),
        shield: .gradient, isMono: false
    )

    // B "Warm paper": warm off-white (a warm near-black in dark mode), white cards, SF Mono caps labels
    // and the streak in SF Mono bold.
    static let warmPaper = DirectionTheme(
        id: "B", name: "Warm paper",
        background: DirectionTheme.color(0xF7F4EF, 0x16130F),
        card: DirectionTheme.color(0xFFFFFF, 0x221E19),
        separator: DirectionTheme.color(0xECE6DC, 0x322C25),
        primary: DirectionTheme.color(0x1F1B16, 0xF4EFE7),
        secondary: DirectionTheme.color(0x6B6359, 0xADA497),
        accent: DirectionTheme.color(0x5B3FF5, 0x6A50FF),
        mark: DirectionTheme.color(0x5B3FF5, 0x8E7BFF),
        shield: .accent, isMono: true
    )

    // B2, B refined (owner, 2026-11-10: B wins; the gradient stays only in the app icon): no gradient
    // anywhere, C's glow behind the shield as a milestone moment, a soft fade above the paywall's button,
    // and a one-color SF Symbol for the Instagram setup row (owner: a stand-in, not a recolored glyph).
    static let warmPaper2 = DirectionTheme(
        id: "B2", name: "Warm paper, refined",
        background: DirectionTheme.color(0xF7F4EF, 0x16130F),
        card: DirectionTheme.color(0xFFFFFF, 0x221E19),
        separator: DirectionTheme.color(0xECE6DC, 0x322C25),
        primary: DirectionTheme.color(0x1F1B16, 0xF4EFE7),
        secondary: DirectionTheme.color(0x6B6359, 0xADA497),
        accent: DirectionTheme.color(0x5B3FF5, 0x6A50FF),
        mark: DirectionTheme.color(0x5B3FF5, 0x8E7BFF),
        shield: .accent, isMono: true,
        glowsOnMilestones: true, fadesAboveFooter: true, instagramSymbol: "camera", compactsOnShortHeights: true
    )

    // C "Night calm": dark blue-grey (pale lavender-grey in light mode); purple only as the shield's soft
    // glow and on the main button (the toggles keep the accent, as in every direction).
    static let nightCalm = DirectionTheme(
        id: "C", name: "Night calm",
        background: DirectionTheme.color(0xECEDF5, 0x10131F),
        card: DirectionTheme.color(0xF8F8FC, 0x1A1E2E),
        separator: DirectionTheme.color(0xDCDEEA, 0x262B3E),
        primary: DirectionTheme.color(0x141726, 0xE9EBF5),
        secondary: DirectionTheme.color(0x565C75, 0x9CA2BC),
        accent: DirectionTheme.color(0x5B3FF5, 0x6A50FF),
        mark: DirectionTheme.color(0x565C75, 0x9CA2BC),
        shield: .glow, isMono: false
    )

    private static func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

extension View {
    // A direction's card: its fill, no outline.
    func directionCard(_ theme: DirectionTheme) -> some View {
        background(theme.card, in: RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous))
    }
}
#endif
