import SwiftUI

// v1 addition (owner, 2026-11-09): the real Instagram for 15 minutes, twice a day, no PIN, for what
// instagram.com can't do (PostMode). UnreelView shows it on iOS 26+ while protection is on and Instagram
// isn't locked. Idle: what it's for and how many are left today (under the description, never beside it);
// running: the time left and End now. D3: in the design system (a ThemeRow; at accessibility sizes the
// symbol is left out so the text gets the width).
struct PostWindowCard: View {
    @State private var isConfirming = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var postMode: PostMode { PostMode.shared }

    var body: some View {
        Group {
            if postMode.isOpen {
                running
            } else {
                idle
            }
        }
        .themeCard()
        .confirmationDialog(Text("Post in Instagram"), isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Open Instagram") {
                HomeLog.write("unreel tap: Open Instagram (post window)")
                Task {
                    await postMode.start()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Instagram opens for 15 minutes. You can do this twice a day.")
        }
    }

    private var idle: some View {
        let isLeft = postMode.leftToday > 0
        return Button {
            HomeLog.write("unreel tap: Post in Instagram")
            isConfirming = true
        } label: {
            ThemeRow(symbol: "plus.app.fill") {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text("Post in Instagram")
                    Group {
                        Text("Use the real app for music or Close Friends.")
                        if isLeft {
                            Text("\(postMode.leftToday) left today")
                        } else {
                            Text("Back tomorrow")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            } trailing: {
                if isLeft {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isLeft)
    }

    // The time left, read every second while the card is on screen.
    private var running: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeRow(symbol: "plus.app.fill", title: Text("Post in Instagram"),
                     description: Text("Use the real app for music or Close Friends."), isPadded: false)
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs))
                : AnyLayout(HStackLayout(spacing: Theme.Space.s))
            layout {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let time = Duration.seconds((postMode.remaining ?? 0).rounded(.up)).formatted(.time(pattern: .minuteSecond))
                    Text("\(time) left")
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.primary)
                }
                Spacer(minLength: 0)
                Button {
                    HomeLog.write("unreel tap: End now (post window)")
                    postMode.end()
                } label: {
                    Text("End now")
                }
                .buttonStyle(SecondaryButtonStyle(isCompact: true))
            }
        }
        .padding(Theme.Space.m)
    }
}
