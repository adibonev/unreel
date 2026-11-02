import FamilyControls
import SwiftUI

// Phase 4a: Screen Time access, the Instagram selection and the browser-hole experiment. Reached from
// the debug menu until Phase 6's onboarding.
struct ProtectionView: View {
    var protection: Protection
    @Environment(\.dismiss) private var dismiss
    @State private var isPickerPresented = false
    @State private var selection: FamilyActivitySelection

    init(protection: Protection) {
        self.protection = protection
        _selection = State(initialValue: protection.selection)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    status
                    if protection.status == .off {
                        Text("Screen Time access for Unreel was turned off. Allow it again to turn protection back on.")
                    }
                }

                Section {
                    if protection.authorization == .approved {
                        Label("Screen Time access is allowed.", systemImage: "checkmark")
                    } else {
                        Button("Allow Screen Time access") {
                            Task {
                                await protection.requestAuthorization()
                            }
                        }
                        .disabled(protection.isRequestingAuthorization)
                    }
                } header: {
                    Text("Screen Time")
                } footer: {
                    Text("Unreel uses Screen Time only to notice when the real Instagram is used.")
                }

                if protection.authorization == .approved {
                    Section {
                        Button("Choose Instagram and instagram.com") {
                            isPickerPresented = true
                        }
                        ForEach(Array(protection.selection.applicationTokens), id: \.self) { token in
                            Label(token)
                        }
                        ForEach(Array(protection.selection.webDomainTokens), id: \.self) { token in
                            Label(token)
                        }
                        ForEach(Array(protection.selection.categoryTokens), id: \.self) { token in
                            Label(token)
                        }
                        if !protection.hasOneApp {
                            problem("Select exactly one app: Instagram.")
                        }
                        if protection.hasCategories {
                            problem("Don't select categories, only the Instagram app.")
                        }
                        if !protection.hasWebsite {
                            problem("The instagram.com website is missing. In the picker, search for instagram.com and select it.")
                        }
                    } header: {
                        Text(verbatim: "Instagram")
                    }

                    // Debug tool (until Phase 7): the browser-hole experiment. A toggle that's on can
                    // always be turned off.
                    Section {
                        Toggle("(a) Shield instagram.com", isOn: Binding(
                            get: { protection.shieldsWebDomains },
                            set: { protection.setShieldsWebDomains($0) }
                        ))
                        .disabled(!protection.shieldsWebDomains && !protection.hasWebsite)
                        Toggle("(b) Block instagram.com (web filter)", isOn: Binding(
                            get: { protection.filtersWebContent },
                            set: { protection.setFiltersWebContent($0) }
                        ))
                        Toggle("(c) Web filter only while Unreel isn't open", isOn: Binding(
                            get: { protection.filtersWhileAway },
                            set: { protection.setFiltersWhileAway($0) }
                        ))
                    } header: {
                        Text("Browser hole experiment")
                    } footer: {
                        Text("After each change: open instagram.com in Safari, then pull to refresh Home.")
                    }
                }
            }
            .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
            .onChange(of: selection) { _, newSelection in
                if newSelection != protection.selection {
                    protection.save(newSelection)
                }
            }
            .navigationTitle("Protection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch protection.status {
        case .notSetUp:
            Label("Protection isn't set up", systemImage: "shield")
                .font(.headline)
                .foregroundStyle(.secondary)
        case .on:
            Label("Protection is on", systemImage: "checkmark.shield.fill")
                .font(.headline)
                .foregroundStyle(.green)
        case .off:
            Label("Protection is off", systemImage: "exclamationmark.shield.fill")
                .font(.headline)
                .foregroundStyle(.red)
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
    }
}
