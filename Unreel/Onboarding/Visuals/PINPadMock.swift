import SwiftUI

// The PIN step's picture: the PIN screen's own dots (filled once a PIN is set) over a number pad, the
// screen the trusted person will type on. A picture, not a keypad: nothing in it can be tapped.
struct PINPadMock: View {
    let isSet: Bool
    @ScaledMetric(relativeTo: .body) private var keySize: CGFloat = Theme.Space.xxl

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", ""]]

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            PINDots(count: 4, filled: isSet ? 4 : 0)
            Grid(horizontalSpacing: Theme.Space.s, verticalSpacing: Theme.Space.xs) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            let digit = rows[row][column]
                            Text(verbatim: digit)
                                .font(.body.monospacedDigit())
                                .foregroundStyle(Theme.primary)
                                .frame(width: keySize, height: keySize)
                                .background(digit.isEmpty ? Color.clear : Theme.background, in: Circle())
                        }
                    }
                }
            }
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity)
        .themeCard()
        .accessibilityHidden(true)
    }
}
