import SwiftUI

// What the finished automation looks like in the Shortcuts app: When Instagram Is Opened, Run
// Immediately, Open Unreel. Shown until the owner's setup video is bundled (AutomationVideoSlot).
struct ShortcutsMock: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row {
                Text("When")
                    .font(.headline)
                InstagramAppIcon(size: 24)
                Text(verbatim: "Instagram")
                    .foregroundStyle(Color.blue)
                Text("Is Opened")
                    .foregroundStyle(Color.blue)
            }
            row {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.orange)
                Text("Run Immediately")
                Spacer(minLength: 4)
                Image(systemName: "checkmark")
                    .font(.headline)
                    .foregroundStyle(Color.blue)
            }
            row {
                unreelTile
                Text("Open Unreel")
                    .font(.headline)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground).opacity(0.6), in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(Color.primary.opacity(0.08))
        }
        .accessibilityElement(children: .combine)
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) {
            content()
        }
        .font(.subheadline)
        .lineLimit(2)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var unreelTile: some View {
        UnreelIcon(size: 24, cornerRadius: 6)
    }
}
