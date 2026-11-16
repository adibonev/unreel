import SwiftUI

// The automation setup video (portrait, 30–45 s, muted, looping) once the owner's recording is
// bundled as automation-setup.mp4; the Shortcuts mock until then.
struct AutomationVideoSlot: View {
    private static let videoURL = Bundle.main.url(forResource: "automation-setup", withExtension: "mp4")

    var body: some View {
        if let url = Self.videoURL {
            LoopingVideo(url: url)
                .aspectRatio(9 / 16, contentMode: .fit)
                .frame(maxHeight: Theme.Size.picture)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        } else {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ShortcutsMock()
                Text("When you're done, it should look like this.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
