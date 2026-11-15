import SwiftUI
import UIKit

// D3 (owner, 2026-11-10): Unreel's design system, direction B2 "Warm paper" from the D2 previews: a warm
// off-white with white cards (a neutral graphite in dark mode, owner 2026-11-11), one accent (#5B3FF5),
// SF Pro with SF Mono for the section labels, the 8-point grid, two corner radii, no card outlines and no
// gradient (it stays only in the app icon). The Unreel tab, the paywall and onboarding (D4.1) use it; the
// other screens move over in D4. Screens and components use these tokens, never raw values.
enum Theme {
    // MARK: Colors (light, dark)
    // Dark mode is neutral graphite with no warm tint (owner, 2026-11-11: build 108's warm dark read as brown);
    // light mode keeps the warm paper. Every text and toggle pair checked: text 4.5:1 or more, fills 3:1.

    static let background = Theme.color(0xF7F4EF, 0x0E0E10)
    static let card = Theme.color(0xFFFFFF, 0x1C1C1F)
    // A sheet over the app (D5's milestone): the paper in light mode, the card's graphite in dark mode, so
    // its edge reads over the dimmed near-black screen behind it (owner, 2026-11-15).
    static let sheet = Theme.color(0xF7F4EF, 0x1C1C1F)
    // Hairlines between rows, the beige secondary button and neutral badges.
    static let separator = Theme.color(0xECE6DC, 0x2C2C30)
    static let primary = Theme.color(0x1F1B16, 0xF5F5F7)
    // Secondary text and every SF Symbol (one color).
    static let secondary = Theme.color(0x6B6359, 0xA1A1A6)
    // Fills: the primary button, toggles, progress. In dark mode the same hue a little lighter, so toggles
    // reach 3:1 on the dark cards and white button text stays at 5:1.
    static let accent = Theme.color(0x5B3FF5, 0x6A50FF)
    // The accent as a symbol or text: checks, selection marks, the shield, the trial line.
    static let mark = Theme.color(0x5B3FF5, 0x8E7BFF)
    static let onAccent = Theme.color(0xFFFFFF, 0xFFFFFF)
    // Real warnings only (owner, 2026-11-10): problems in orange; "off" and destructive actions in red.
    // Apple's increased-contrast system orange, and a red just as dark, so text keeps 4.5:1 on the cards and
    // the beige button (the default system orange is 2.2:1 on white).
    static let warning = Theme.color(0xC93400, 0xFF9F0A)
    static let danger = Theme.color(0xCA0013, 0xFF6961)

    // MARK: Spacing (the 8-point grid) and radius

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let card: CGFloat = 16
        // Buttons and other controls.
        static let control: CGFloat = 12
    }

    // MARK: Type: four sizes per screen (titles, body, footnote, the streak), SF Mono for the section labels

    static let title = Font.title.bold()
    static let sectionLabel = Font.system(.footnote, design: .monospaced, weight: .semibold)
    static let sectionLabelTracking: CGFloat = 1.6
    // Scaled with Dynamic Type where it's used (@ScaledMetric).
    static let streakSize: CGFloat = 64
    // Today's numbers under the streak (Hidden today): the title's size, so no new size on the screen.
    static let stat = Font.title.bold()

    // SF Pro, not SF Mono (owner, 2026-11-11: no slashed zero); the screen adds .monospacedDigit().
    static func streak(size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }

    // MARK: Moments

    // The milestone glow behind the shield: a soft accent glow, static (when it shows: MilestoneRule).
    enum Glow {
        static let opacity = 0.45
        // Relative to the shield's height.
        static let size: CGFloat = 1.8
        static let blur: CGFloat = 0.5
    }

    // The paywall's soft fade above its button, so the plans visibly scroll under it (onboarding's too).
    static let fadeHeight: CGFloat = 40

    // MARK: Sizes (D4.1, onboarding)

    enum Size {
        // A page's symbol in its accent tile, at the top of each onboarding step.
        static let pageIcon: CGFloat = 64
        // The same on a short page (D4.2: the question's six answers fit the iPhone SE without scrolling).
        static let compactPageIcon: CGFloat = 40
        // A page's scroll area shorter than this is short (the iPhone SE's is about 505 pt).
        static let shortPage: CGFloat = 600
        // Home Screen icons in the pictures (Instagram's, Unreel's, the feed), with their names under them.
        static let appIcon: CGFloat = 56
        // A Home Screen icon's corner radius, as a share of its size (the system's icon shape).
        static let appIconRadius: CGFloat = 0.24
        // The tallest picture on a page (the welcome's phone, the automation video).
        static let picture: CGFloat = 440
    }

    // The one shadow, for something that floats over another surface: the login card over Instagram's page,
    // and the icons and the phone in the pictures.
    static let shadow = Theme.color(0x1F1B16, 0x000000)
    static let shadowOpacity = 0.15
    // The dim around a coach mark's cut-out (D4.4), in the shadow's color; stronger in dark mode, over
    // Instagram's black feed.
    static let dimOpacity = 0.55
    static let darkDimOpacity = 0.75
    // A phone's frame in the pictures: near-black in both modes, like a real phone (a light frame was the
    // brightest thing on the dark welcome page).
    static let deviceFrame = Theme.color(0x1F1B16, 0x000000)

    private static func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}
