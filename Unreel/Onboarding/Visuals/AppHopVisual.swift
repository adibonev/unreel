import SwiftUI

// The redirect in one picture: Instagram tapped on the Home Screen → Unreel opens by itself. The
// arrow pulses; with Reduce Motion it stays still.
struct AppHopVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 18) {
            AppIconTile(app: .instagram, isHighlighted: true)
            Image(systemName: "arrow.right")
                .font(.title2.bold())
                .foregroundStyle(Color.unreelAccent)
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
            AppIconTile(app: .unreel)
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .unreelCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("You tap Instagram, and Unreel opens by itself."))
    }
}
