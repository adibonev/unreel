import FamilyControls
import SwiftUI

// Phase 4: Screen Time access and the Instagram selection, plus debug buttons for the shield. Phase 5:
// the PIN toggles and the PIN. Reached from the debug menu until Phase 6's onboarding and settings.
struct ProtectionView: View {
    private struct PINEntry: Identifiable {
        let id = UUID()
        let purpose: PINEntryView.Purpose
    }

    var protection: Protection
    @Environment(\.dismiss) private var dismiss
    @State private var isPickerPresented = false
    @State private var selection: FamilyActivitySelection
    @State private var pinEntry: PINEntry?
    @State private var isWithoutPINShown = false

    private var toggles: PINToggles { PINToggles.shared }
    private var pinLock: PINLock { PINLock.shared }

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

                Section {
                    toggle(.reelsInDMs, "Reels sent in DMs", "A reel someone sends you plays on its own, without the next ones.")
                    toggle(.stories, "Stories", "Off hides the story tray, highlights and stories.")
                } header: {
                    Text("Allowed")
                } footer: {
                    Text("Turning something off works right away. Turning it back on needs the PIN, or takes 48 hours without it.")
                }

                Section {
                    if pinLock.isSet {
                        Label("A PIN is set.", systemImage: "lock.fill")
                        Button("Change PIN") {
                            tap("Change PIN") {
                                pinEntry = PINEntry(purpose: .change)
                            }
                        }
                        Button("Remove PIN", role: .destructive) {
                            tap("Remove PIN") {
                                pinEntry = PINEntry(purpose: .allow { PINLock.shared.remove() })
                            }
                        }
                    } else {
                        Label("No PIN is set.", systemImage: "lock.open")
                        Button("Set PIN") {
                            tap("Set PIN") {
                                pinEntry = PINEntry(purpose: .choose)
                            }
                        }
                    }
                } header: {
                    Text(verbatim: "PIN")
                } footer: {
                    Text("Optional. Someone you trust chooses the PIN and keeps it.")
                }
            }
            .sheet(item: $pinEntry) { entry in
                PINEntryView(purpose: entry.purpose)
            }
            .alert(Text("Takes 48 hours"), isPresented: $isWithoutPINShown) {
            } message: {
                Text("Without the PIN, this change takes 48 hours. Coming in 5b.")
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

    // Turning a toggle off is stricter and always free; turning it on needs the PIN, or without one
    // set takes 48 hours (5b). With a PIN set, "I don't have the PIN" leads to the 48 hours too.
    private func toggle(_ toggle: PINToggle, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
        Toggle(isOn: Binding(
            get: { toggles.on.contains(toggle) },
            set: { isOn in
                tap("\(toggle.rawValue) \(isOn ? "on" : "off")") {
                    guard isOn else {
                        toggles.set(toggle, isOn: false)
                        return
                    }
                    if pinLock.isSet {
                        pinEntry = PINEntry(purpose: .allow { PINToggles.shared.set(toggle, isOn: true) })
                    } else {
                        isWithoutPINShown = true
                    }
                }
            }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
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
