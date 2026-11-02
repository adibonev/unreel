import SwiftUI
import UIKit

// Phase 4b: above the pages while the real Instagram is shielded (iOS mutes its notifications); gone
// once the automation runs again and lifts the shield. Texts shared with the shield's notification.
// Apps can't see whether an automation is on, so "Check" is the Redirect screen's "Test now": it
// opens Instagram, and the automation, if it's on, brings you back and lifts the shield.
struct ShieldBanner: View {
    private var redirect: Redirect { Redirect.shared }
    // The outcome shown is this banner's own check, not an earlier test on the Redirect screen.
    @State private var hasChecked = false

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
                HStack(spacing: 8) {
                    Button {
                        HomeLog.write("shield banner: Open Shortcuts")
                        UIApplication.shared.open(URL(string: "shortcuts://")!)
                    } label: {
                        Text("Open Shortcuts", tableName: "Penalty",
                             comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        HomeLog.write("shield banner: Check")
                        hasChecked = true
                        redirect.startTest()
                    } label: {
                        Text("Check", tableName: "Penalty",
                             comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Instagram to check the Unreel automation (if it's on, it brings you back to Unreel and the block ends).")
                    }
                    .buttonStyle(.bordered)
                    .disabled(redirect.isTesting)
                }
                .controlSize(.small)
                if hasChecked, !redirect.isTesting, let outcome = redirect.outcome {
                    checkResult(outcome)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground))
    }

    // After a check that works the shield is lifted and the banner is gone.
    @ViewBuilder
    private func checkResult(_ outcome: Redirect.Outcome) -> some View {
        switch outcome {
        case .works:
            EmptyView()
        case .wrongAction:
            Text("Your automation opens Unreel with **Open App**. Replace it with the **Open Unreel** action under Unreel (Unreel's icon).")
        case .failed:
            Text("The automation didn't run. Is it on?", tableName: "Penalty",
                 comment: "Banner in Unreel while the real Instagram app is blocked: after Check, when the Unreel automation didn't bring you back.")
        case .instagramMissing:
            Text("Install Instagram from the App Store, then test again.")
        }
    }
}
