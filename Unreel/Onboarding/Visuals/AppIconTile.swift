import SwiftUI

// A Home Screen-style app icon with its name, for the onboarding illustrations: Instagram's icon (see
// InstagramAppIcon) or Unreel's gradient shield, both the same size. The names are plain text.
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
            Group {
                if app == .instagram {
                    InstagramAppIcon(size: size)
                } else {
                    RoundedRectangle(cornerRadius: size * 0.24)
                        .fill(LinearGradient.unreel)
                        .overlay {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: size * 0.42, weight: .medium))
                                .foregroundStyle(.white)
                        }
                        .frame(width: size, height: size)
                }
            }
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
