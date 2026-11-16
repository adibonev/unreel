import SwiftUI

// An iPhone-style passcode keypad: 1–9 and 0 as large round keys with the letters under the digits,
// Cancel bottom left, Delete bottom right. Keys grow with Dynamic Type up to a size that still fits an
// iPhone SE's width.
struct PINKeypad: View {
    let isEnabled: Bool
    let canDelete: Bool
    let onDigit: (String) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    private static let letters = ["2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL", "6": "MNO", "7": "PQRS", "8": "TUV", "9": "WXYZ"]
    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]]
    @ScaledMetric(relativeTo: .title) private var scaledKeySize: CGFloat = 76

    private var keySize: CGFloat { min(scaledKeySize, 84) }

    var body: some View {
        Grid(horizontalSpacing: 22, verticalSpacing: 14) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { digit in
                        key(digit)
                    }
                }
            }
            GridRow {
                Button("Cancel", action: onCancel)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    // Like the keys, it grows only as far as it still fits its key (D8: German "Abbrechen"
                    // was cut to "Abbrec…" at the largest sizes on the iPhone SE).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: keySize, height: keySize)
                key("0")
                Button(action: onDelete) {
                    Image(systemName: "delete.left")
                        .font(.title2)
                        .frame(width: keySize, height: keySize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Delete"))
                .opacity(canDelete ? 1 : 0)
                .disabled(!canDelete)
            }
        }
    }

    private func key(_ digit: String) -> some View {
        Button {
            onDigit(digit)
        } label: {
            VStack(spacing: 0) {
                Text(verbatim: digit)
                    .font(.system(.title, design: .rounded))
                if let letters = Self.letters[digit] {
                    Text(verbatim: letters)
                        .font(.caption.bold())
                        .kerning(1.5)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(.primary)
            .frame(width: keySize, height: keySize)
        }
        .buttonStyle(PINKeyButtonStyle())
        .accessibilityLabel(Text(verbatim: digit))
        // Locked: the digits fade, Cancel still works.
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
    }
}
