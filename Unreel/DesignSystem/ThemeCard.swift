import SwiftUI

extension View {
    // A card: Theme.card's fill and the card radius, no outline (cards stand apart by spacing and fill).
    func themeCard() -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}
