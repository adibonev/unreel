import ManagedSettings
import ManagedSettingsUI
import UIKit

// Phase 4b: the shield over the real Instagram.
class ShieldConfigExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            title: ShieldConfiguration.Label(
                text: String(localized: "Instagram is blocked", comment: "Shield over the real Instagram app: title."),
                color: .label
            ),
            subtitle: ShieldConfiguration.Label(
                text: String(localized: "Instagram's notifications are paused until the Unreel automation is back on.", comment: "Shield over the real Instagram app: text under the title. iOS mutes a blocked app's notifications; the block ends when the Unreel automation (in Apple's Shortcuts app) runs again."),
                color: .secondaryLabel
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: String(localized: "Open Unreel", comment: "Shield over the real Instagram app: main button, and the title of the notification it sends (tapping it opens Unreel)."),
                color: .white
            ),
            primaryButtonBackgroundColor: .systemBlue,
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: String(localized: "Close", comment: "Shield over the real Instagram app: second button; closes Instagram."),
                color: .systemBlue
            )
        )
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        configuration(shielding: application)
    }
}
