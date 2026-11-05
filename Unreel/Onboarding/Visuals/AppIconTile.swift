import SwiftUI

// A Home Screen-style app icon with its name, for the onboarding illustrations. Instagram is a
// generic camera tile with its name in text only, never its logo, glyph or gradient (App Review,
// trademark); Unreel is its own gradient shield.
struct AppIconTile: View {
    enum App {
        case instagram
        case unreel
    }

    let app: App
    var isHighlighted = false
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 60

    var body: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: size * 0.24)
                .fill(app == .instagram ? AnyShapeStyle(Color(white: 0.24).gradient) : AnyShapeStyle(LinearGradient.unreel))
                .overlay {
                    Image(systemName: app == .instagram ? "camera" : "checkmark.shield.fill")
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
                .overlay {
                    if isHighlighted {
                        RoundedRectangle(cornerRadius: size * 0.3)
                            .strokeBorder(Color.unreelAccent, lineWidth: 3)
                            .padding(-6)
                    }
                }
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
            Text(verbatim: app == .instagram ? "Instagram" : "Unreel")
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: app == .instagram ? "Instagram" : "Unreel"))
    }
}
