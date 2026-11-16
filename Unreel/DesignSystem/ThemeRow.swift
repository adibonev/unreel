import SwiftUI

// A row: an SF Symbol in the secondary color, a title, an optional description under it, and a trailing
// control (a check, a chevron, a spinner). At accessibility text sizes the symbol is left out, so the text
// gets the width. Unpadded, it can be a Toggle's label (the switch then sits where the control would).
struct ThemeRow<Title: View, Trailing: View>: View {
    private let symbol: String?
    private let description: Text?
    private let isPadded: Bool
    private let title: Title
    private let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 24

    init(symbol: String?, description: Text? = nil, isPadded: Bool = true,
         @ViewBuilder title: () -> Title, @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol
        self.description = description
        self.isPadded = isPadded
        self.title = title()
        self.trailing = trailing()
    }

    // At accessibility sizes the trailing control goes under the title, as in iOS Settings, so the title
    // gets the row's whole width (D8: on the iPhone SE long Bulgarian words broke mid-word and German
    // "Datenschutzrichtlinie" was cut beside a check or an arrow).
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    texts
                        .frame(maxWidth: .infinity, alignment: .leading)
                    trailing
                }
            } else {
                HStack(spacing: Theme.Space.m) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.body)
                            .foregroundStyle(Theme.secondary)
                            .frame(width: iconWidth)
                            .accessibilityHidden(true)
                    }
                    texts
                    Spacer(minLength: Theme.Space.xs)
                    trailing
                }
            }
        }
        .padding(isPadded ? Theme.Space.m : 0)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            title
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            if let description {
                description
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension ThemeRow where Trailing == EmptyView {
    init(symbol: String?, description: Text? = nil, isPadded: Bool = true, @ViewBuilder title: () -> Title) {
        self.init(symbol: symbol, description: description, isPadded: isPadded, title: title, trailing: { EmptyView() })
    }
}

extension ThemeRow where Title == Text {
    init(symbol: String?, title: Text, description: Text? = nil, isPadded: Bool = true, @ViewBuilder trailing: () -> Trailing) {
        self.init(symbol: symbol, description: description, isPadded: isPadded, title: { title }, trailing: trailing)
    }
}

extension ThemeRow where Title == Text, Trailing == EmptyView {
    init(symbol: String?, title: Text, description: Text? = nil, isPadded: Bool = true) {
        self.init(symbol: symbol, description: description, isPadded: isPadded, title: { title }, trailing: { EmptyView() })
    }
}
