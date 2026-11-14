import SwiftUI

// What the finished automation looks like in the Shortcuts app: When Instagram Is Opened, Run
// Immediately, Open Unreel. Shown until the owner's setup video is bundled (AutomationVideoSlot). D4.1:
// its rows are paper-colored blocks on a card, the app's choices in the accent's text color.
struct ShortcutsMock: View {
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = Theme.Space.l

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            row {
                Text("When")
                    .fontWeight(.semibold)
                InstagramAppIcon(size: iconSize)
                Text(verbatim: "Instagram")
                    .foregroundStyle(Theme.mark)
                Text("Is Opened")
                    .foregroundStyle(Theme.mark)
            }
            row {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(Theme.secondary)
                Text("Run Immediately")
                Spacer(minLength: Theme.Space.xxs)
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.mark)
            }
            row {
                UnreelIcon(size: iconSize, cornerRadius: iconSize * Theme.Size.appIconRadius)
                Text("Open Unreel")
                    .fontWeight(.semibold)
            }
        }
        .padding(Theme.Space.s)
        .themeCard()
        .accessibilityElement(children: .combine)
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: Theme.Space.xs) {
            content()
        }
        .foregroundStyle(Theme.primary)
        .lineLimit(2)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
    }
}
