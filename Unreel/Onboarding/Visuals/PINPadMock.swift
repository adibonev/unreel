import SwiftUI

// The PIN step's picture: four PIN dots (filled once a PIN is set) over a number pad, the screen the
// trusted person will type on.
struct PINPadMock: View {
    let isSet: Bool

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", ""]]

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                ForEach(0..<4, id: \.self) { _ in
                    Circle()
                        .fill(isSet ? Color.unreelAccent : Color.clear)
                        .overlay {
                            Circle().strokeBorder(Color.unreelAccent, lineWidth: 2)
                        }
                        .frame(width: 14, height: 14)
                }
            }
            Grid(horizontalSpacing: 12, verticalSpacing: 10) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            let digit = rows[row][column]
                            Text(verbatim: digit)
                                .font(.title3.monospacedDigit())
                                .frame(width: 44, height: 44)
                                .background(digit.isEmpty ? Color.clear : Color.secondary.opacity(0.15), in: Circle())
                        }
                    }
                }
            }
        }
        .padding(20)
        .unreelCard()
        .accessibilityHidden(true)
    }
}
