import FamilyControls
import SwiftUI

// Phase 4: Screen Time access and the Instagram selection, plus debug buttons for the shield. Reached
// from the debug menu until Phase 6's onboarding.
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
                            let start = ContinuousClock.now
                            logTap("Allow Screen Time access", since: start)
                            Task {
                                await protection.requestAuthorization()
                                logTap("Allow Screen Time access, answered", since: start)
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
                            tap("Choose Instagram and instagram.com") {
                                isPickerPresented = true
                            }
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

                    // Debug tool (until Phase 7): the monitor's state is in Home's URL log.
                    Section {
                        if protection.isShielded {
                            Label("Shield is on", systemImage: "lock.fill")
                                .foregroundStyle(.orange)
                        } else {
                            Label("Shield is off", systemImage: "lock.open")
                                .foregroundStyle(.secondary)
                        }
                        Button("Shield now") {
                            tap("Shield now") {
                                protection.shieldNow()
                            }
                        }
                        Button("Lift shield") {
                            tap("Lift shield") {
                                protection.liftShield()
                            }
                        }
                    } header: {
                        Text("Shield (debug)")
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
                        tap("Done") {
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch protection.status {
        case .checking:
            ProgressView()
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

    // Debug tool (until Phase 7): every tap in Home's URL log with how long its action took (build 65:
    // taps that seemed to do nothing).
    private func tap(_ name: String, _ action: () -> Void) {
        let start = ContinuousClock.now
        action()
        logTap(name, since: start)
    }

    private func logTap(_ name: String, since start: ContinuousClock.Instant) {
        HomeLog.write("protection tap: \(name) (\(Int((ContinuousClock.now - start) / .milliseconds(1))) ms)")
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
    }
}
