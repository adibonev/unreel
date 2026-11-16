import SwiftUI

// What the finished automation looks like in the Shortcuts app on iOS 26 (owner, 2026-11-16, from
// Design/refs/shortcut-example.png): the trigger card "When [Instagram] [+] is [Opened] (>)" with its arrow
// tile and ✕, and the action card "Open Unreel" with its ✕, a divider and "Open When Run" switched on.
// Shown until the owner's setup video is bundled (AutomationVideoSlot).
// In Shortcuts' own system colors, so it follows light and dark mode as Shortcuts does, on Shortcuts' grouped
// background. A picture of an iOS screen: drawn at a fixed size (no Dynamic Type; owner, 2026-11-14) and
// scaled as a whole to the width it's given. The trigger's words come from one localized sentence with the
// two tokens as placeholders, so each language keeps iOS's own word order.
struct ShortcutsMock: View {
    // The drawing's own width (an iPhone screen's card width); everything is scaled from it.
    private static let designWidth: CGFloat = 360
    @State private var availableWidth: CGFloat = 0
    @State private var height: CGFloat = 0

    private var scale: CGFloat {
        availableWidth > 0 ? availableWidth / Self.designWidth : 1
    }

    // The page's width comes from an empty frame, so the drawing (360 pt before it's scaled) never
    // widens the page: it's drawn over that frame, scaled to it (SE screenshots: it pushed the page wider).
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height * scale)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
            .overlay(alignment: .topLeading) {
                drawing
                    .frame(width: Self.designWidth)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .scaleEffect(scale, anchor: .topLeading)
            }
            .dynamicTypeSize(.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(Self.triggerSentence) + Text(verbatim: ", ") + Text("Open Unreel")
                                + Text(verbatim: ", ") + Text("Open When Run"))
    }

    // MARK: Drawing (in points of the design width)

    private enum Size {
        static let text: CGFloat = 18
        static let actionText: CGFloat = 19
        static let cardRadius: CGFloat = 24
        static let cardPadding: CGFloat = 14
        static let tokenHeight: CGFloat = 32
        static let tokenRadius: CGFloat = 9
        static let icon: CGFloat = 22
        static let actionIcon: CGFloat = 30
        static let close: CGFloat = 28
        static let chevron: CGFloat = 28
        static let toggle = CGSize(width: 51, height: 31)
    }

    private var drawing: some View {
        VStack(spacing: Theme.Space.m) {
            triggerCard
            actionCard
        }
        .padding(Theme.Space.xs)
        .background(Color(uiColor: .systemGroupedBackground), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    @Environment(\.colorScheme) private var colorScheme

    private var triggerCard: some View {
        HStack(alignment: .top, spacing: Theme.Space.xs) {
            ShortcutsFlowLayout(spacing: 7, lineSpacing: 8) {
                arrowTile
                ForEach(Array(triggerItems.enumerated()), id: \.offset) { _, item in
                    switch item {
                    case .word(let word):
                        Text(verbatim: word)
                            .font(.system(size: Size.text))
                            .foregroundStyle(Color(uiColor: .label))
                            .frame(height: Size.tokenHeight)
                    case .app:
                        token {
                            InstagramAppIcon(size: Size.icon)
                            Text(verbatim: "Instagram")
                        }
                        token {
                            Image(systemName: "plus")
                                .font(.system(size: Size.text, weight: .regular))
                        }
                    case .state:
                        token {
                            Text(String(localized: "Opened", comment: Self.openedComment))
                        }
                        Image(systemName: "chevron.right.circle")
                            .font(.system(size: Size.chevron, weight: .light))
                            .foregroundStyle(Color(uiColor: .systemBlue))
                            .frame(height: Size.tokenHeight)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            closeButton
        }
        .padding(Size.cardPadding)
        .background(cardColor, in: RoundedRectangle(cornerRadius: Size.cardRadius, style: .continuous))
    }

    private var actionCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.s) {
                UnreelIcon(size: Size.actionIcon, cornerRadius: Size.actionIcon * Theme.Size.appIconRadius)
                Text("Open Unreel")
                    .font(.system(size: Size.actionText))
                    .foregroundStyle(Color(uiColor: .label))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: Theme.Space.xs)
                closeButton
            }
            .padding(Size.cardPadding)
            Rectangle()
                .fill(Color(uiColor: .separator))
                .frame(height: 1)
            HStack(spacing: Theme.Space.s) {
                Text("Open When Run")
                    .font(.system(size: Size.text))
                    .foregroundStyle(Color(uiColor: .label))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: Theme.Space.xs)
                toggleOn
            }
            .padding(.horizontal, Size.cardPadding)
            .padding(.vertical, Theme.Space.s)
        }
        .background(cardColor, in: RoundedRectangle(cornerRadius: Size.cardRadius, style: .continuous))
    }

    // Shortcuts' cards: white on the light grouped background, raised graphite on black.
    private var cardColor: Color {
        Color(uiColor: .secondarySystemGroupedBackground)
    }

    // The trigger's leading tile: a gray rounded square with an arrow (Shortcuts' "app" trigger symbol).
    private var arrowTile: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color(uiColor: .systemGray))
            .frame(width: Size.icon, height: Size.icon)
            .overlay {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(uiColor: .systemBackground))
            }
            .frame(height: Size.tokenHeight)
    }

    // A blue token on its tinted pill (the app, "+", the state).
    private func token<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 6) {
            content()
        }
        .font(.system(size: Size.text))
        .foregroundStyle(Color(uiColor: .systemBlue))
        .lineLimit(1)
        .padding(.horizontal, 9)
        .frame(height: Size.tokenHeight)
        .background(Color(uiColor: .systemBlue).opacity(colorScheme == .dark ? 0.16 : 0.1),
                    in: RoundedRectangle(cornerRadius: Size.tokenRadius, style: .continuous))
    }

    private var closeButton: some View {
        Circle()
            .fill(Color(uiColor: .tertiarySystemFill))
            .frame(width: Size.close, height: Size.close)
            .overlay {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
            }
            .frame(height: Size.tokenHeight)
    }

    // The switch, drawn: on, in Shortcuts' green (it's a picture, not a control).
    private var toggleOn: some View {
        Capsule()
            .fill(Color(uiColor: .systemGreen))
            .frame(width: Size.toggle.width, height: Size.toggle.height)
            .overlay(alignment: .trailing) {
                Circle()
                    .fill(.white)
                    .frame(width: Size.toggle.height - 4, height: Size.toggle.height - 4)
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                    .padding(2)
            }
    }

    // MARK: The trigger's words

    private enum TriggerItem {
        case word(String)
        case app
        case state
    }

    // %1$@ is the app token (with its "+"), %2$@ the state token (with its chevron).
    private static var triggerFormat: String {
        String(localized: "When %1$@ is %2$@",
               comment: "Shortcuts mock: the automation's trigger as iOS 26 Shortcuts shows it (\"When [Instagram] [+] is [Opened]\"). %1$@ = the app token, %2$@ = the state token (\"Opened\"). Keep the words and their order exactly as Shortcuts shows them in this language.")
    }

    private static let openedComment: StaticString = "Shortcuts mock: the state token in the trigger (\"When Instagram is [Opened]\"), as iOS 26 Shortcuts shows it in this language."

    private static var triggerSentence: String {
        triggerFormat.replacingOccurrences(of: "%1$@", with: "Instagram")
            .replacingOccurrences(of: "%2$@", with: String(localized: "Opened", comment: openedComment))
    }

    private var triggerItems: [TriggerItem] {
        var items: [TriggerItem] = []
        var rest = Self.triggerFormat[...]
        while !rest.isEmpty {
            let app = rest.range(of: "%1$@")
            let state = rest.range(of: "%2$@")
            let next = [app, state].compactMap { $0 }.min { $0.lowerBound < $1.lowerBound }
            let text = next.map { rest[..<$0.lowerBound] } ?? rest
            items += text.split(whereSeparator: \.isWhitespace).map { .word(String($0)) }
            guard let next else { break }
            items.append(next == app ? .app : .state)
            rest = rest[next.upperBound...]
        }
        return items
    }
}
