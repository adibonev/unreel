#if DEBUG
import SwiftUI

// D2: a labeled group of the Unreel tab: the label (SF Mono caps in B), the content, its footnote.
struct DirectionSection<Content: View>: View {
    let theme: DirectionTheme
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: theme.space) {
            Text(title)
                .font(theme.label)
                .tracking(theme.labelTracking)
                .textCase(.uppercase)
                .foregroundStyle(theme.secondary)
                .padding(.horizontal, theme.space)
            content
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, theme.space)
            }
        }
    }
}
#endif
