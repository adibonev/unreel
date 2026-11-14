import SwiftUI

// What iOS will ask after "Allow Screen Time access": a system prompt where the user taps Continue. Drawn
// as a card in the design system (D4.1): the hourglass in the accent, its buttons in the accent's text
// color, placeholder lines for the system's text. A picture of an iOS screen, so it doesn't reflow with
// Dynamic Type (owner, 2026-11-14): at most the default size.
struct ScreenTimePromptMock: View {
    var body: some View {
        VStack(spacing: Theme.Space.s) {
            Image(systemName: "hourglass")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.mark)
                .accessibilityHidden(true)
            Text("Allow Screen Time access")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .multilineTextAlignment(.center)
            VStack(spacing: Theme.Space.xs) {
                Capsule().fill(Theme.separator).frame(height: Theme.Space.xs)
                Capsule().fill(Theme.separator).frame(height: Theme.Space.xs).padding(.horizontal, Theme.Space.l)
            }
            .accessibilityHidden(true)
            RowDivider(leading: 0)
            HStack {
                Text("Continue")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.mark)
                Image(systemName: "hand.tap.fill")
                    .foregroundStyle(Theme.mark)
                    .accessibilityHidden(true)
            }
            RowDivider(leading: 0)
            Text("Don't Allow")
                .foregroundStyle(Theme.mark)
        }
        .padding(Theme.Space.m)
        .themeCard()
        // Narrower than the page, like the system's alert.
        .padding(.horizontal, Theme.Space.xl)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .combine)
    }
}
