import SwiftUI

// Onboarding's "When you open Instagram": you tap Instagram on the Home Screen, Unreel opens, and you're
// in your feed without Reels. All three tiles are the same size. A column when the row doesn't fit
// (iPhone SE, large text). The arrows pulse; with Reduce Motion they stay still.
struct OpenSequenceVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = Theme.Size.appIcon

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.xs) {
                tappedInstagram
                arrow("arrow.right")
                AppIconTile(app: .unreel)
                arrow("arrow.right")
                FeedTile(size: size)
            }
            VStack(spacing: Theme.Space.xs) {
                tappedInstagram
                arrow("arrow.down")
                AppIconTile(app: .unreel)
                arrow("arrow.down")
                FeedTile(size: size)
            }
        }
        .padding(.vertical, Theme.Space.l)
        .padding(.horizontal, Theme.Space.s)
        .frame(maxWidth: .infinity)
        .themeCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("You tap Instagram, Unreel opens, and you see your Feed without short videos."))
    }

    private var tappedInstagram: some View {
        AppIconTile(app: .instagram)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "hand.tap.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.mark)
                    .padding(Theme.Space.xxs)
                    .background(Theme.card, in: Circle())
                    .offset(x: Theme.Space.xs, y: -Theme.Space.xs)
            }
    }

    private func arrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.mark)
            .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
    }
}
