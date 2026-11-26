import SwiftUI

// The demo's PIN screen: PINEntryView's dots, keypad and shake, checked against DemoMode's PIN instead of
// the Keychain's. The demo PIN is shown under the dots, so the reviewer doesn't need the notes. "I don't
// have the PIN" starts the 48 hours instead, as in the app (round 3: the waiting changes in the demo too).
struct DemoPINView: View {
    // True when the PIN was right and the change was made.
    let check: @MainActor (String) -> Bool
    let startWaiting: @MainActor () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var digits = ""
    @State private var isWrong = false
    @State private var isBusy = false
    @State private var shakes: CGFloat = 0
    @State private var isWithoutPIN = false

    var body: some View {
        CenteredScroll {
            if isWithoutPIN {
                withoutPIN
            } else {
                passcode
            }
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
                Text("Enter the PIN")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                PINDots(count: PINRecord.length, filled: digits.count)
                    .modifier(ShakeEffect(shakes: shakes))
                    .padding(.vertical, 6)
                Group {
                    if isWrong {
                        Text("Wrong PIN. In the demo, it's 1234.")
                    } else {
                        Text("In the demo, the PIN is 1234.")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 36, alignment: .top)
            }
            .padding(.horizontal, 24)
            PINKeypad(
                isEnabled: true,
                canDelete: !digits.isEmpty && !isBusy,
                onDigit: { typeDigit($0) },
                onDelete: { digits.removeLast() },
                onCancel: { dismiss() }
            )
            Button("I don't have the PIN") {
                isWithoutPIN = true
            }
            .font(.subheadline.weight(.semibold))
            .tint(.unreelAccent)
        }
        .padding(.vertical, 24)
    }

    // PINEntryView's own words and buttons.
    private var withoutPIN: some View {
        VStack(spacing: 20) {
            Image(systemName: "clock.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.unreelAccent)
                .accessibilityHidden(true)
            Text("Without the PIN, this happens in 48 hours. You can cancel it until then.")
                .font(.body)
                .multilineTextAlignment(.center)
            Button {
                startWaiting()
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

    private func typeDigit(_ digit: String) {
        guard digits.count < PINRecord.length, !isBusy else { return }
        digits += digit
        guard digits.count == PINRecord.length else { return }
        let pin = digits
        isBusy = true
        Task {
            // Let the last dot show filled before the PIN is used.
            try? await Task.sleep(for: .milliseconds(150))
            if check(pin) {
                dismiss()
            } else {
                isWrong = true
                withAnimation(reduceMotion ? nil : .linear(duration: 0.4)) {
                    shakes += 1
                }
            }
            digits = ""
            isBusy = false
        }
    }
}
