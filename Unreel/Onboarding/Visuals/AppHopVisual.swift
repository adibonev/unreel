import SwiftUI

// The redirect in one picture: Instagram tapped on the Home Screen → Unreel opens by itself. The
// arrow pulses; with Reduce Motion it stays still.
struct AppHopVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Space.l) {
            AppIconTile(app: .instagram)
            Image(systemName: "arrow.right")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.mark)
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
            AppIconTile(app: .unreel)
        }
        .padding(.vertical, Theme.Space.l)
        .padding(.horizontal, Theme.Space.m)
        .frame(maxWidth: .infinity)
        .themeCard()
        // A picture: past this size its icons and names were wider than the iPhone SE's page (D8: the
        // login step lost its right margin at the largest text sizes).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("You tap Instagram, and Unreel opens by itself."))
    }
}
