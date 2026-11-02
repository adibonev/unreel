import SwiftUI
import UIKit

// Phase 4b: above the pages while the real Instagram is shielded (iOS mutes its notifications); gone
// once the automation runs again and lifts the shield. Texts shared with the shield's notification.
struct ShieldBanner: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text("Instagram is blocked", tableName: "Penalty",
                     comment: "Notification when the real Instagram app gets blocked, and the banner in Unreel while it is: title.")
                    .font(.subheadline.weight(.semibold))
                Text("Its notifications are paused. Turn the Unreel automation back on in Shortcuts to get them back.", tableName: "Penalty",
                     comment: "Notification when the real Instagram app gets blocked, and the banner in Unreel while it is: text. iOS mutes a blocked app's notifications; the block ends when the Unreel automation (in Apple's Shortcuts app, use its name in this language) runs again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    HomeLog.write("shield banner: Open Shortcuts")
                    UIApplication.shared.open(URL(string: "shortcuts://")!)
                } label: {
                    Text("Open Shortcuts", tableName: "Penalty",
                         comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground))
    }
}
