import Combine
import SwiftUI

// Phase 5: the PIN for a less strict change, choosing a new PIN (twice), or both (changing it).
// Without the PIN the change waits 48 hours (5b). Opened from the Protection screen until Phase 6's
// settings screen.
struct PINEntryView: View {
    enum Purpose {
        // Made at once with the PIN.
        case allow(LessStrictChange)
        // No PIN yet: free (stricter).
        case choose
        // The current PIN, then the new one. Without it: removed in 48 hours, then a new one.
        case change
    }

    private enum Step: Equatable {
        case check
        case choose
        case confirm(String)
        // "I don't have the PIN": the 48-hour path.
        case withoutPIN
    }

    let purpose: Purpose
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step
    @State private var digits = ""
    @State private var message: Text?
    @State private var isBusy = false
    // Read again every 15 s: the lock ends while the screen may be open.
    @State private var now = Date.now
    @FocusState private var isFocused: Bool

    private var pinLock: PINLock { PINLock.shared }

    init(purpose: Purpose) {
        self.purpose = purpose
        if case .choose = purpose {
            _step = State(initialValue: .choose)
        } else {
            _step = State(initialValue: .check)
        }
    }

    // What waits 48 hours without the PIN.
    private var changeWithoutPIN: LessStrictChange {
        if case .allow(let change) = purpose {
            return change
        }
        return .removePIN
    }

    var body: some View {
        NavigationStack {
            Form {
                if step == .withoutPIN {
                    Section {
                        if changeWithoutPIN == .removePIN {
                            Text("Without the PIN, it's removed in 48 hours. Then you can set a new one.")
                        } else {
                            Text("Without the PIN, this happens in 48 hours. You can cancel it until then.")
                        }
                        Button("Start the 48 hours") {
                            PendingChanges.shared.start(changeWithoutPIN)
                            dismiss()
                        }
                    }
                } else if step == .check, let lockEnd {
                    // The whole hour, from the stored attempts: no field until it ends (build 70: the
                    // lock was only noticed when the right PIN was refused).
                    Section {
                        Label {
                            Text("Too many wrong attempts. Try again at \(lockEnd.formatted(date: .omitted, time: .shortened)).")
                        } icon: {
                            Image(systemName: "lock.fill")
                        }
                        .font(.headline)
                        .foregroundStyle(.orange)
                    } header: {
                        title
                    }
                    Section {
                        withoutPINButton
                    }
                } else {
                    Section {
                        SecureField(text: $digits) {
                            Text(verbatim: String(repeating: "•", count: PINRecord.length))
                        }
                        .keyboardType(.numberPad)
                        .focused($isFocused)
                        .onChange(of: digits) { _, newDigits in
                            entered(newDigits)
                        }
                    } header: {
                        title
                    } footer: {
                        if let message {
                            message
                        } else if step == .choose {
                            Text("Hand the phone to someone you trust: they choose the 4 digits and keep them.")
                        }
                    }
                    if step == .check {
                        Section {
                            withoutPINButton
                        }
                    }
                }
            }
            .navigationTitle(Text(verbatim: "PIN"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                isFocused = true
                if step == .check, let lockEnd {
                    HomeLog.write("pin: opened while locked until " + lockEnd.formatted(date: .omitted, time: .shortened))
                }
            }
            .onReceive(Timer.publish(every: 15, on: .main, in: .common).autoconnect()) { date in
                now = date
            }
        }
    }

    private var withoutPINButton: some View {
        Button("I don't have the PIN") {
            HomeLog.write("pin: without the PIN")
            step = .withoutPIN
        }
    }

    private var title: Text {
        switch step {
        case .check, .withoutPIN: Text("Enter the PIN")
        case .choose: Text("Choose a new 4-digit PIN")
        case .confirm: Text("Enter the new PIN again")
        }
    }

    // When the lock ends, for display: the time left is trusted, the clock time shown is this phone's.
    private var lockEnd: Date? {
        pinLock.record?.lockRemaining(at: TrustedClock.shared.reading).map { now.addingTimeInterval($0) }
    }

    private func entered(_ text: String) {
        let pin = String(text.filter { $0.isASCII && $0.isNumber }.prefix(PINRecord.length))
        guard pin == text else {
            digits = pin
            return
        }
        guard pin.count == PINRecord.length, !isBusy else { return }
        digits = ""
        switch step {
        case .check:
            Task { await check(pin) }
        case .choose:
            message = nil
            step = .confirm(pin)
        case .confirm(let first):
            guard pin == first else {
                message = Text("The two PINs don't match. Choose again.")
                step = .choose
                return
            }
            isBusy = true
            Task {
                await pinLock.set(pin)
                dismiss()
            }
        case .withoutPIN:
            break
        }
    }

    private func check(_ pin: String) async {
        isBusy = true
        let result = await pinLock.check(pin)
        isBusy = false
        switch result {
        case .correct:
            if case .allow(let change) = purpose {
                PendingChanges.shared.apply(change)
                dismiss()
            } else {
                message = nil
                step = .choose
            }
        case .wrong(let attemptsLeft):
            message = Text("Wrong PIN. Attempts left: \(attemptsLeft)")
        case .locked:
            // Shown from the stored lock instead.
            now = .now
            message = nil
        }
    }
}
