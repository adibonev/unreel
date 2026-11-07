import SwiftUI

// The proof that the automation works, from Instagram opened on the Home Screen: onboarding's proof step
// and the Unreel tab's "Test again". Unreel doesn't open Instagram itself: iOS never ran the automation
// for a launch made by Unreel (builds 80–81). Coming back without it, or waiting ~30 s, shows the help.
struct AutomationProofView: View {
    private var redirect: Redirect { Redirect.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AppHopVisual()
            if !redirect.isInstagramInstalled {
                Label("Instagram isn't installed", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text("Install Instagram from the App Store, then come back here.")
            } else if redirect.hasPassedProof {
                Label("It works. The automation brought you back.", systemImage: "checkmark.circle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.green)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    step(1, "Go to your Home Screen.")
                    step(2, "Tap Instagram.")
                    step(3, "Unreel opens by itself.")
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .unreelCard()
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Waiting for Instagram…")
                        .foregroundStyle(.secondary)
                }
                if redirect.needsProofHelp {
                    AutomationHelp()
                }
            }
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number.formatted())
                .font(.headline.monospacedDigit())
                .foregroundStyle(Color.unreelAccent)
                .frame(minWidth: 18)
            Text(text)
        }
    }
}
