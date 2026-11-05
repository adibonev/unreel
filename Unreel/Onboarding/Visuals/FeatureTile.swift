import SwiftUI

// What changes: one thing Unreel hides or keeps, as a tile with a short label and one line of detail.
struct FeatureTile: View {
    let symbol: String
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let isKept: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                IconTile(symbol: symbol, color: color)
                Spacer(minLength: 4)
                Image(systemName: isKept ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, isKept ? Color.green : Color.red)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.headline)
                .strikethrough(!isKept, color: .red.opacity(0.7))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .unreelCard()
        .accessibilityElement(children: .combine)
    }
}
