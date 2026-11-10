import SwiftUI

// v1 addition (owner, 2026-11-09): the real Instagram for 15 minutes, twice a day, no PIN, for what
// instagram.com can't do (PostMode). UnreelView shows it on iOS 26+ while protection is on and Instagram
// isn't locked. Idle: what it's for and how many are left today; running: the time left and End now.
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
        .unreelCard()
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
            HStack(spacing: 12) {
                header(showsCount: true)
                Spacer(minLength: 8)
                if isLeft {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isLeft)
    }

    // The time left, read every second while the card is on screen.
    private var running: some View {
        VStack(alignment: .leading, spacing: 12) {
            header(showsCount: false)
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let time = Duration.seconds((postMode.remaining ?? 0).rounded(.up)).formatted(.time(pattern: .minuteSecond))
                    Text("\(time) left")
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                Spacer(minLength: 0)
                Button {
                    HomeLog.write("unreel tap: End now (post window)")
                    postMode.end()
                } label: {
                    Text("End now")
                        .font(.body.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
    }

    // The icon beside the text, above it at accessibility text sizes (like the Home feed cards); the count
    // under the description, never beside it (Bulgarian squeezed the text into a narrow column).
    private func header(showsCount: Bool) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            IconTile(symbol: "plus.app.fill", color: .pink)
            VStack(alignment: .leading, spacing: 2) {
                Text("Post in Instagram")
                    .foregroundStyle(.primary)
                Text("Use the real app for music or Close Friends.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if showsCount {
                    Group {
                        if postMode.leftToday > 0 {
                            Text("\(postMode.leftToday) left today")
                        } else {
                            Text("Back tomorrow")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
