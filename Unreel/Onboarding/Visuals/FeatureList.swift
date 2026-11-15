import SwiftUI

// A feature list (How it works, the "When you open Instagram" step): the Unreel tab's rows (a neutral
// symbol, a title, one line under it) with hairlines between them. Callers put it on a card.
struct FeatureList: View {
    struct Item {
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if index > 0 {
                    RowDivider()
                }
                ThemeRow(symbol: item.symbol, title: Text(item.title), description: Text(item.detail))
                    .accessibilityElement(children: .combine)
            }
        }
    }
}
