import SwiftUI

// A Home Screen-style app icon with its name, for the onboarding illustrations: Instagram's icon (see
// InstagramAppIcon) or Unreel's app icon (UnreelIcon), both the same size. The names are plain text.
struct AppIconTile: View {
    enum App {
        case instagram
        case unreel
    }

    let app: App
    @ScaledMetric private var size: CGFloat

    init(app: App, size: CGFloat = Theme.Size.appIcon) {
        self.app = app
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            Group {
                if app == .instagram {
                    InstagramAppIcon(size: size)
                } else {
                    UnreelIcon(size: size, cornerRadius: size * Theme.Size.appIconRadius)
                }
            }
            .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.xs, y: Theme.Space.xxs)
            Text(verbatim: app == .instagram ? "Instagram" : "Unreel")
                .font(.footnote)
                .foregroundStyle(Theme.primary)
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: app == .instagram ? "Instagram" : "Unreel"))
    }
}
