import SwiftUI

// Onboarding's "When you open Instagram": you tap Instagram on the Home Screen, Unreel opens, and you're
// in your feed without Reels. All three tiles are the same size. A column when the row doesn't fit
// (iPhone SE, large text). The arrows pulse; with Reduce Motion they stay still.
struct OpenSequenceVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 52

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                tappedInstagram
                arrow("arrow.right")
                AppIconTile(app: .unreel, size: 52)
                arrow("arrow.right")
                FeedTile(size: size)
            }
            VStack(spacing: 10) {
                tappedInstagram
                arrow("arrow.down")
                AppIconTile(app: .unreel, size: 52)
                arrow("arrow.down")
                FeedTile(size: size)
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .unreelCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("You tap Instagram, Unreel opens, and you see your feed without Reels."))
    }

    private var tappedInstagram: some View {
        AppIconTile(app: .instagram, size: 52)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "hand.tap.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.unreelAccent)
                    .padding(5)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                    .offset(x: 10, y: -10)
            }
    }

    private func arrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.headline)
            .foregroundStyle(Color.unreelAccent)
            .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
    }
}
