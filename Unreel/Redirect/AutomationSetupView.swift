import FamilyControls
import SwiftUI

// The Unreel tab's "Set up the automation" (owner, 2026-11-15), for someone who set Unreel up without the
// Instagram app and installed it later: choose Instagram for Screen Time, the automation's steps (as in
// onboarding), then onboarding's proof. Picking the app counts as a skipped proof until the proof passes,
// so the Automation row says "Not working" if the sheet is closed before that.
struct AutomationSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selection = Protection.shared.selection
    @State private var isPickerPresented = false

    private var protection: Protection { Protection.shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        if protection.hasOneApp, !protection.hasCategories {
                            Label("The Instagram app is selected.", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(Theme.primary)
                        } else {
                            Text("In the list, select the Instagram app.")
                                .foregroundStyle(Theme.secondary)
                        }
                        Button {
                            isPickerPresented = true
                        } label: {
                            Text("Choose Instagram")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    // What it looks like when done, above the steps' card (not in it).
                    AutomationVideoSlot()
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        Text("Open Unreel instead of Instagram")
                            .font(.headline)
                            .foregroundStyle(Theme.primary)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(RedirectView.steps.indices, id: \.self) { index in
                            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                                Text((index + 1).formatted())
                                    .font(.body.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(Theme.mark)
                                    .frame(minWidth: Theme.Space.m)
                                Text(RedirectView.steps[index])
                                    .foregroundStyle(Theme.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(Theme.Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .themeCard()
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        Text("Check that it works")
                            .font(.headline)
                            .foregroundStyle(Theme.primary)
                            .accessibilityAddTraits(.isHeader)
                        Text("Go to your Home Screen and open Instagram. Unreel should open by itself.")
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        AutomationProofView()
                    }
                }
                .padding(Theme.Space.m)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Set up the automation"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Up to two lines on whole words (D8: Bulgarian "Настрой автоматизацията" was cut on one).
                ToolbarItem(placement: .principal) {
                    Text("Set up the automation")
                        .font(.headline)
                        .foregroundStyle(Theme.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(Theme.accent)
        .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
        .onChange(of: selection) { _, newSelection in
            guard newSelection != protection.selection else { return }
            let wasWithoutApp = protection.isWithoutApp
            protection.save(newSelection)
            if wasWithoutApp, !protection.isWithoutApp {
                Redirect.shared.setProofSkipped(true)
            }
        }
        .onAppear {
            Redirect.shared.startWatching()
        }
        .onDisappear {
            Redirect.shared.stopWatching()
        }
    }
}
