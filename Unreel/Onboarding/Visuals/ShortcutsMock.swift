import SwiftUI

// What the finished automation looks like in the Shortcuts app: When Instagram Is Opened, Run
// Immediately, Open Unreel. Shown until the owner's setup video is bundled (AutomationVideoSlot). D4.1:
// its rows are paper-colored blocks on a card, the app's choices in the accent's text color.
// A picture of an iOS screen, so it doesn't reflow with Dynamic Type (owner, 2026-11-14: at the largest
// sizes its words broke mid-word): drawn at most at the default text size with every row on one line, as
// wide as the page, and scaled down as a whole when that's still too wide (e.g. Bulgarian on the iPhone SE).
struct ShortcutsMock: View {
    // The drawing's width with every row on one line (measured on a hidden copy), its height, and the
    // width the page offers.
    @State private var oneLineWidth: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var availableWidth: CGFloat = 0

    private let iconSize = Theme.Space.l

    // As wide as the page, or as wide as its rows on one line if that's wider; then scaled to the page.
    private var width: CGFloat {
        max(availableWidth, oneLineWidth)
    }

    private var scale: CGFloat {
        guard width > 0, availableWidth > 0 else { return 1 }
        return min(1, availableWidth / width)
    }

    var body: some View {
        card
            .frame(width: width > 0 ? width : nil)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width > 0 ? width * scale : nil, height: height > 0 ? height * scale : nil, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
            .background {
                card
                    .fixedSize()
                    .hidden()
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { oneLineWidth = $0 }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .combine)
    }

    private var card: some View {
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
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: Theme.Space.xs) {
            content()
        }
        .foregroundStyle(Theme.primary)
        .lineLimit(1)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
    }
}
