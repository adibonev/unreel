import SwiftUI

// The Unreel tab's "Test again": onboarding's proof in a sheet (Instagram opened from the Home Screen
// must bring the user back). Passing it clears a skipped proof.
struct AutomationTestView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Go to your Home Screen and open Instagram. Unreel should open by itself.")
                        .fixedSize(horizontal: false, vertical: true)
                    AutomationProofView()
                }
                .padding(24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(Text("Check that it works"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(.unreelAccent)
        .onAppear {
            Redirect.shared.startWatching()
        }
        .onDisappear {
            Redirect.shared.stopWatching()
        }
    }
}
