import SwiftUI

// A feature list (intro pages 2–4, the "When you open Instagram" step): the Unreel tab's rows (a neutral
// symbol, a title, one line under it) with hairlines between them. Callers put it on a card. Hidden rows
// end in an eye with a slash, kept rows in the accent's check (D4.1: no colored tiles).
struct FeatureList: View {
    enum Mark {
        case hidden
        case kept
        case none
    }

    struct Item {
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    let mark: Mark
    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if index > 0 {
                    RowDivider()
                }
                ThemeRow(symbol: item.symbol, title: Text(item.title), description: Text(item.detail)) {
                    trailing
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch mark {
        case .hidden:
            // At the check's size: smaller, its slash didn't show and it read as a plain eye (owner, 2026-11-14).
            Image(systemName: "eye.slash")
                .font(.body)
                .foregroundStyle(Theme.secondary)
                .accessibilityLabel(Text("Hidden"))
        case .kept:
            Image(systemName: "checkmark.circle.fill")
                .font(.body)
                .foregroundStyle(Theme.mark)
                .accessibilityLabel(Text("Kept"))
        case .none:
            EmptyView()
        }
    }
}
