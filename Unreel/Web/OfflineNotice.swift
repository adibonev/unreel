import SwiftUI

// D8 (owner, 2026-11-16): over the web view when Instagram's page didn't load for lack of a connection (no
// internet, a timeout, a lost connection). A small card in the design system (B2) with "Try again", which
// loads the page that failed (WebTab.retryAfterOffline). Filters and navigation stay as they are.
struct OfflineNotice: View {
    let retry: () -> Void

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title2)
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
            Text("Instagram didn't load.")
                .font(.headline)
                .foregroundStyle(Theme.primary)
                .accessibilityAddTraits(.isHeader)
            Text("Check your internet connection, then try again.")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
            Button {
                retry()
            } label: {
                Text("Try again")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, Theme.Space.xs)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(Theme.Space.l)
        .themeCard()
        .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.s)
        .tint(Theme.accent)
    }
}
