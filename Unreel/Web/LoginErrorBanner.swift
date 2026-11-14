import SwiftUI

// Our own message at the top of the login page after a failed login (owner, 2026-11-14): Instagram ends
// one (a wrong password, too many tries, an extra check) on "/?e=<code>" with no message, and the app
// goes back to its login page (WebTab). Instagram's own error on the login page stays as it is. A card in
// the design system with a way to dismiss it; it goes by itself once the login succeeds (BrowserStore),
// and VoiceOver hears it.
struct LoginErrorBanner: View {
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(Theme.warning)
                .accessibilityHidden(true)
            Text("That didn't work. Check your username and password, or try again in a few minutes.")
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Dismiss"))
            // The tap area reaches past the card's padding, the symbol lines up with the text.
            .padding(.vertical, -Theme.Space.s)
            .padding(.trailing, -Theme.Space.s)
        }
        .padding(Theme.Space.m)
        .themeCard()
        .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.xs)
        .onAppear {
            AccessibilityNotification.Announcement(
                String(localized: "That didn't work. Check your username and password, or try again in a few minutes.",
                       comment: "Over Instagram's login page after a failed login (a wrong password, too many tries or an extra check), with a button to dismiss it.")
            ).post()
        }
    }
}
