import FamilyControls
import SwiftUI
import UIKit

// Phase 4: Screen Time access and the Instagram selection, plus debug buttons for the shield. Phase 5:
// the PIN toggles, the PIN, changes waiting 48 hours, Stop protection and the streak. Reached from the
// debug menu until Phase 6's onboarding and settings.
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
    // A less strict change asked for with no PIN set: it waits 48 hours once confirmed.
    @State private var withoutPIN: LessStrictChange?

    private var toggles: PINToggles { PINToggles.shared }
    private var pinLock: PINLock { PINLock.shared }
    private var pending: PendingChanges { PendingChanges.shared }

    // After "Stop protection": also over Instagram when the 48 hours end while Unreel is closed.
    static var stoppedText: Text {
        Text("Unreel still hides Reels. To open the real Instagram again, delete the Unreel automation: in Shortcuts, tap Automation, swipe left on it and tap Delete.")
    }

    init(protection: Protection) {
        self.protection = protection
        _selection = State(initialValue: protection.selection)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    status
                    switch protection.status {
                    case .on:
                        Label("Days protected: \(protection.streakDays)", systemImage: "flame")
                    case .off:
                        Text("Screen Time access for Unreel was turned off. Allow it again to turn protection back on.")
                    case .stopped:
                        Self.stoppedText
                        Button {
                            tap("Open Shortcuts") {
                                UIApplication.shared.open(URL(string: "shortcuts://")!)
                            }
                        } label: {
                            Text("Open Shortcuts", tableName: "Penalty",
                                 comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
                        }
                        Button("Turn protection back on") {
                            tap("Turn protection back on") {
                                protection.resume()
                            }
                        }
                    case .checking, .notSetUp:
                        EmptyView()
                    }
                }

                if !pending.all.isEmpty {
                    Section {
                        ForEach(pending.all) { item in
                            waiting(item.change)
                        }
                    } header: {
                        Text("Waiting")
                    } footer: {
                        Text("Without the PIN, a change happens 48 hours after you ask for it. You can cancel it until then.")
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
                                pinEntry = PINEntry(purpose: .allow(.removePIN))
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

                if protection.status == .on, !pending.isPending(.stopProtection) {
                    Section {
                        Button("Stop protection", role: .destructive) {
                            tap("Stop protection") {
                                askForLessStrict(.stopProtection)
                            }
                        }
                    } footer: {
                        Text("With the PIN, protection stops at once. Without it, it stops 48 hours later.")
                    }
                }
            }
            .sheet(item: $pinEntry) { entry in
                PINEntryView(purpose: entry.purpose)
            }
            .alert(Text("This takes 48 hours"), isPresented: Binding(
                get: { withoutPIN != nil },
                set: { if !$0 { withoutPIN = nil } }
            ), presenting: withoutPIN) { change in
                Button("Start the 48 hours") {
                    tap("Start the 48 hours") {
                        PendingChanges.shared.start(change)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Without the PIN, this happens in 48 hours. You can cancel it until then.")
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
        case .stopped:
            Label("Protection is stopped", systemImage: "shield.slash")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    // A change waiting its 48 hours: what, the time left (trusted, read every second) and Cancel.
    private func waiting(_ change: LessStrictChange) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                switch change {
                case .turnOn(.reelsInDMs): Text("Turn on Reels sent in DMs")
                case .turnOn(.stories): Text("Turn on Stories")
                case .removePIN: Text("Remove the PIN")
                case .stopProtection: Text("Stop protection")
                }
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text("Happens in \(Duration.seconds(pending.remaining(change) ?? 0).formatted(.time(pattern: .hourMinuteSecond)))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("Cancel") {
                tap("Cancel \(change.logName)") {
                    pending.cancel(change)
                }
            }
            .buttonStyle(.borderless)
        }
    }

    // A less strict change: the PIN, or without one set, 48 hours. With a PIN set, the PIN screen's
    // "I don't have the PIN" leads to the 48 hours too.
    private func askForLessStrict(_ change: LessStrictChange) {
        if pinLock.isSet {
            pinEntry = PINEntry(purpose: .allow(change))
        } else {
            withoutPIN = change
        }
    }

    // Turning a toggle off is stricter and always free.
    private func toggle(_ toggle: PINToggle, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
        Toggle(isOn: Binding(
            get: { toggles.on.contains(toggle) },
            set: { isOn in
                tap("\(toggle.rawValue) \(isOn ? "on" : "off")") {
                    if isOn {
                        askForLessStrict(.turnOn(toggle))
                    } else {
                        toggles.set(toggle, isOn: false)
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
