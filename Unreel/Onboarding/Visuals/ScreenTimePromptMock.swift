import SwiftUI

// What iOS will ask after "Allow Screen Time access": a system prompt where the user taps Continue.
struct ScreenTimePromptMock: View {
    var body: some View {
        VStack(spacing: 12) {
            IconTile(symbol: "hourglass", color: .indigo)
            Text("Allow Screen Time access")
                .font(.subheadline.bold())
                .multilineTextAlignment(.center)
            VStack(spacing: 6) {
                Capsule().fill(.secondary.opacity(0.3)).frame(height: 6)
                Capsule().fill(.secondary.opacity(0.3)).frame(height: 6).padding(.horizontal, 24)
            }
            .accessibilityHidden(true)
            Divider()
            HStack {
                Text("Continue")
                    .bold()
                    .foregroundStyle(Color.blue)
                Image(systemName: "hand.tap.fill")
                    .foregroundStyle(Color.unreelAccent)
                    .accessibilityHidden(true)
            }
            Divider()
            Text("Don't Allow")
                .foregroundStyle(Color.blue)
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: 260)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
