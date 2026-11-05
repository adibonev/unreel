import SwiftUI

// The passcode dots above the keypad: one per digit, filled as they're typed.
struct PINDots: View {
    let count: Int
    let filled: Int

    var body: some View {
        HStack(spacing: 20) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index < filled ? Color.primary : Color.clear)
                    .overlay {
                        Circle().strokeBorder(Color.primary, lineWidth: 1.5)
                    }
                    .frame(width: 14, height: 14)
            }
        }
        .animation(.snappy(duration: 0.15), value: filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("PIN digits entered: \(filled) of \(count)"))
    }
}
