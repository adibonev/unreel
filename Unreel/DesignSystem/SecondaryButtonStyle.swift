import SwiftUI

// The beige button: Theme.separator's fill with primary text, or red text for a destructive role. Full
// width, or compact (fits its text, for a button inside a row) with a tap area of at least 44 pt.
struct SecondaryButtonStyle: ButtonStyle {
    var isCompact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isCompact ? .footnote.weight(.semibold) : .body.weight(.semibold))
            .foregroundStyle(configuration.role == .destructive ? Theme.danger : Theme.primary)
            .frame(maxWidth: isCompact ? nil : .infinity)
            .padding(.horizontal, isCompact ? Theme.Space.s : Theme.Space.m)
            .padding(.vertical, isCompact ? Theme.Space.xs : Theme.Space.m)
            .background(Theme.separator, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
