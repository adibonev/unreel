import SwiftUI

// A disabled large prominent button: the shape and size of `.borderedProminent` at `.controlSize(.large)`
// (a capsule from iOS 26, a rounded rectangle before), in a tinted grey with dimmed text. The system's
// disabled fill showed as a black pill on the login card in dark mode (build 91).
struct DisabledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.secondary)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .background {
                if #available(iOS 26, *) {
                    Capsule()
                        .fill(Color.unreelAccent.opacity(0.14))
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.unreelAccent.opacity(0.14))
                }
            }
    }
}
