import SwiftUI

// A feature list (intro pages 2–4, the "When you open Instagram" step): each row an icon tile, a bold
// title and one line, with Settings-style dividers. Callers put it on a card. Hidden rows have muted
// tiles and end in an eye with a slash; kept rows end in a green check.
struct FeatureList: View {
    enum Mark {
        case hidden
        case kept
        case none
    }

    struct Item {
        let symbol: String
        let color: Color
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    let mark: Mark
    let items: [Item]
    // IconTile's size, to start the dividers at the text.
    @ScaledMetric(relativeTo: .body) private var tileSize: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if index > 0 {
                    Divider()
                        .padding(.leading, tileSize + 14)
                }
                HStack(spacing: 14) {
                    IconTile(symbol: item.symbol, color: item.color)
                        .saturation(mark == .hidden ? 0.55 : 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.headline)
                        Text(item.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    switch mark {
                    case .hidden:
                        Image(systemName: "eye.slash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.red.opacity(0.75))
                            .accessibilityLabel(Text("Hidden"))
                    case .kept:
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.green)
                            .accessibilityLabel(Text("Kept"))
                    case .none:
                        EmptyView()
                    }
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
