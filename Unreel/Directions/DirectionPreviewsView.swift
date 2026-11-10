#if DEBUG
import SwiftUI

// D2, debug menu only (Debug builds): the four directions' Unreel tab and paywall, to compare them on a
// device. Debug text that users never see, so it isn't in the String Catalog.
struct DirectionPreviewsView: View {
    var body: some View {
        NavigationStack {
            List(DirectionTheme.all) { theme in
                Section {
                    NavigationLink {
                        DirectionUnreelView(theme: theme)
                    } label: {
                        Text(verbatim: "Unreel tab")
                    }
                    NavigationLink {
                        DirectionPaywallView(theme: theme)
                    } label: {
                        Text(verbatim: "Paywall")
                    }
                } header: {
                    Text(verbatim: "\(theme.id) \(theme.name)")
                }
            }
            .navigationTitle(Text(verbatim: "D2 directions"))
        }
    }
}
#endif
