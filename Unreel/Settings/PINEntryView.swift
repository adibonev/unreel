import Combine
import SwiftUI

// Phase 5: the PIN for a less strict change, choosing a new PIN (twice), or both (changing it).
// Opened from the Protection screen until Phase 6's settings screen.
struct PINEntryView: View {
    enum Purpose {
        // A less strict change, made once the PIN is right.
        case allow(@MainActor () -> Void)
        // No PIN yet: free (stricter).
        case choose
        // The current PIN, then the new one.
        case change
    }

    private enum Step: Equatable {
        case check
        case choose
        case confirm(String)
        // "I don't have the PIN": the 48-hour path (5b).
        case withoutPIN
    }

    let purpose: Purpose
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step
    @State private var digits = ""
    @State private var message: Text?
    @State private var isBusy = false
    // For the lock: it ends while the screen may be open.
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

    var body: some View {
        NavigationStack {
            Form {
                if step == .withoutPIN {
                    Section {
                        Text("Without the PIN, this change takes 48 hours. Coming in 5b.")
                    }
                } else if step == .check, let until = lockedUntil {
                    // The whole hour, from the stored attempts: no field until it ends (build 70: the
                    // lock was only noticed when the right PIN was refused).
                    Section {
                        Label {
                            Text("Too many wrong attempts. Try again at \(until.formatted(date: .omitted, time: .shortened)).")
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
                if step == .check, let until = lockedUntil {
                    HomeLog.write("pin: opened while locked until " + until.formatted(date: .omitted, time: .shortened))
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

    private var lockedUntil: Date? {
        pinLock.record?.lockedUntil.flatMap { $0 > now ? $0 : nil }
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
                change()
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
