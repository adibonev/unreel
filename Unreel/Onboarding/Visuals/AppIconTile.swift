import SwiftUI

// A Home Screen-style app icon with its name, for the onboarding illustrations: Instagram's icon (see
// InstagramAppIcon) or Unreel's app icon (UnreelIcon), both the same size. The names are plain text.
struct AppIconTile: View {
    enum App {
        case instagram
        case unreel
    }

    let app: App
    @ScaledMetric(relativeTo: .body) private var size: CGFloat

    init(app: App, size: CGFloat = 60) {
        self.app = app
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if app == .instagram {
                    InstagramAppIcon(size: size)
                } else {
                    UnreelIcon(size: size, cornerRadius: size * 0.24)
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
