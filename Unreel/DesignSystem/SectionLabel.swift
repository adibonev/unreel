import SwiftUI

// A section's label: SF Mono caps with wide tracking, in the secondary color (also "Days protected").
struct SectionLabel: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(Theme.sectionLabel)
            .tracking(Theme.sectionLabelTracking)
            .textCase(.uppercase)
            .foregroundStyle(Theme.secondary)
    }
}
