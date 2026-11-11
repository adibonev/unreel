import SwiftUI

// A hairline between rows inside a card, starting under the rows' text (no outlines around cards). At
// accessibility sizes rows have no symbol, so it starts at the padding.
struct RowDivider: View {
    // Where it starts; nil lines it up with a ThemeRow's text.
    var leading: CGFloat?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 24

    var body: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(height: 1 / displayScale)
            .padding(.leading, leading ?? (dynamicTypeSize.isAccessibilitySize ? Theme.Space.m : Theme.Space.m * 2 + iconWidth))
    }
}
