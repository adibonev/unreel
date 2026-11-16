import Combine
import SwiftUI

// Phase 5: the PIN for a less strict change, choosing a new PIN (twice), or both (changing it).
// Without the PIN the change waits 48 hours (5b). Build 86: an iPhone-style passcode screen (dots over
// a round-key keypad) instead of a form with a text field.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step
    @State private var digits = ""
    @State private var message: Text?
    @State private var isBusy = false
    // Wrong PIN or a mismatch: the dots shake and the phone buzzes.
    @State private var shakes: CGFloat = 0
    // Read again every second: the lock's countdown runs while the screen is open.
    @State private var now = Date.now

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
        CenteredScroll {
            if step == .withoutPIN {
                withoutPIN
            } else {
                passcode
            }
        }
        .onAppear {
            if step == .check, let lockRemaining {
                HomeLog.write("pin: opened while locked, \(Int(lockRemaining)) s left")
            }
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
            now = date
        }
        .sensoryFeedback(.error, trigger: shakes)
    }

    private var passcode: some View {
        VStack(spacing: 28) {
            VStack(spacing: 14) {
                Image(systemName: "lock.fill")
                    .font(.title)
                    .foregroundStyle(Color.unreelAccent)
                    .accessibilityHidden(true)
                title
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                PINDots(count: PINRecord.length, filled: digits.count)
                    .modifier(ShakeEffect(shakes: shakes))
                    .padding(.vertical, 6)
                note
                    .font(.footnote)
                    .foregroundStyle(isLocked ? Color.orange : Color.secondary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 36, alignment: .top)
            }
            .padding(.horizontal, 24)
            PINKeypad(
                isEnabled: !isLocked,
                canDelete: !digits.isEmpty && !isBusy,
                onDigit: { typeDigit($0) },
                onDelete: { digits.removeLast() },
                onCancel: {
                    HomeLog.write("pin: cancelled")
                    dismiss()
                }
            )
            if step == .check {
                Button("I don't have the PIN") {
                    HomeLog.write("pin: without the PIN")
                    step = .withoutPIN
                }
                .font(.subheadline.weight(.semibold))
                .tint(.unreelAccent)
            }
        }
        .padding(.vertical, 24)
    }

    // Under the dots: why the last try failed, the lock's countdown, or a hint.
    @ViewBuilder
    private var note: some View {
        if step == .check, let lockRemaining {
            // The whole hour, from the stored attempts: no keys until it ends (build 70: the lock was only
            // noticed when the right PIN was refused).
            let countdown = Duration.seconds(lockRemaining.rounded(.up)).formatted(.time(pattern: .minuteSecond))
            Text("Too many wrong attempts. Try again in \(countdown).")
                .monospacedDigit()
        } else if let message {
            message
        } else if step == .choose {
            Text("Give the phone to someone you trust. They choose the 4 digits and keep them.")
        } else {
            Text(verbatim: " ")
        }
    }

    private var withoutPIN: some View {
        VStack(spacing: 20) {
            Image(systemName: "clock.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.unreelAccent)
                .accessibilityHidden(true)
            Group {
                if changeWithoutPIN == .removePIN {
                    Text("Without the PIN, it's removed in 48 hours. Then you can set a new one.")
                } else {
                    Text("Without the PIN, this happens in 48 hours. You can cancel it until then.")
                }
            }
            .font(.body)
            .multilineTextAlignment(.center)
            Button {
                PendingChanges.shared.start(changeWithoutPIN)
                dismiss()
            } label: {
                Text("Start the 48 hours")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.unreelAccent)
            Button("Cancel") {
                dismiss()
            }
            .tint(.unreelAccent)
        }
        .padding(24)
    }

    private var title: Text {
        switch step {
        case .check, .withoutPIN: Text("Enter the PIN")
        case .choose: Text("Choose a new 4-digit PIN")
        case .confirm: Text("Enter the new PIN again")
        }
    }

    private var isLocked: Bool {
        step == .check && lockRemaining != nil
    }

    // The lock's time left, by the trusted clock; `now` makes the view read it again every second.
    private var lockRemaining: TimeInterval? {
        _ = now
        return pinLock.record?.lockRemaining(at: TrustedClock.shared.reading)
    }

    private func typeDigit(_ digit: String) {
        guard digits.count < PINRecord.length, !isBusy else { return }
        digits += digit
        guard digits.count == PINRecord.length else { return }
        let pin = digits
        isBusy = true
        Task {
            // Let the last dot show filled before the PIN is used.
            try? await Task.sleep(for: .milliseconds(150))
            await entered(pin)
            digits = ""
            isBusy = false
        }
    }

    private func entered(_ pin: String) async {
        switch step {
        case .check:
            await check(pin)
        case .choose:
            message = nil
            step = .confirm(pin)
        case .confirm(let first):
            guard pin == first else {
                message = Text("The two PINs don't match. Choose again.")
                step = .choose
                shake()
                return
            }
            await pinLock.set(pin)
            dismiss()
        case .withoutPIN:
            break
        }
    }

    private func check(_ pin: String) async {
        let result = await pinLock.check(pin)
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
            message = Text("Wrong PIN. \(attemptsLeft) attempts left.")
            shake()
        case .locked:
            // Shown from the stored lock instead.
            now = .now
            message = nil
            shake()
        }
    }

    // Without Reduce Motion the dots swing; the error haptic plays either way.
    private func shake() {
        withAnimation(reduceMotion ? nil : .linear(duration: 0.4)) {
            shakes += 1
        }
    }
}
