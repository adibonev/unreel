import SwiftUI

// The proof that the automation works, from Instagram opened on the Home Screen: onboarding's proof step
// and the Unreel tab's "Test again". Unreel doesn't open Instagram itself: iOS never ran the automation
// for a launch made by Unreel (builds 80–81). Coming back without it, or waiting ~30 s, shows the help.
// D4.1: in the design system with onboarding.
struct AutomationProofView: View {
    private var redirect: Redirect { Redirect.shared }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            AppHopVisual()
            if !redirect.isInstagramInstalled {
                Label("Instagram isn't installed", systemImage: "exclamationmark.triangle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.warning)
                Text("Install Instagram from the App Store, then come back here.")
                    .foregroundStyle(Theme.secondary)
            } else if redirect.hasPassedProof {
                Label {
                    Text("It works. The automation brought you back.")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.primary)
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.mark)
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    step(1, "Go to your Home Screen.")
                    step(2, "Tap Instagram.")
                    step(3, "Unreel opens by itself.")
                }
                .padding(Theme.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeCard()
                HStack(spacing: Theme.Space.s) {
                    ProgressView()
                        .tint(Theme.secondary)
                    Text("Waiting for Instagram…")
                        .foregroundStyle(Theme.secondary)
                }
                if redirect.needsProofHelp {
                    AutomationHelp()
                }
            }
        }
    }

    // At accessibility sizes the number goes above, so the text gets the width (D4.2).
    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Space.s))
        return layout {
            Text(number.formatted())
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.mark)
                .frame(minWidth: Theme.Space.m)
            Text(text)
                .foregroundStyle(Theme.primary)
        }
    }
}
